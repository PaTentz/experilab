class_name SwordModel
extends WeaponModel
## The sword's look, the same for everyone (scenes/weapons/models/sword.tscn, made by tools/bodies/sword.js): from the
## hand cannon's forge, a long straight blade of its blue-black metal split down its length round the same fire, pale
## plates down its spine, five glass cells in the guard (the guard meter). The old one, a katana-ish blade from boxes,
## is kept: scenes/weapons/models/kept/sword_plain.tscn (Sword > Look in Godot: Model). The blade runs along +Y from the hand
## (origin); the edge faces +X. Your Sword builds it in your hand (build() into its pivot,
## its edge heating with your speed); a friend's figure holds one of these, whose edge flares
## while they swing.

const BLADE_COLOR := Color(0.86, 0.9, 1.0)
const EDGE_COLOR := Color(0.75, 0.16, 0.06)   ## (embers: the old plain sword's was cyan, Color(0.3, 0.95, 1.0))
const PARTS := preload("res://scenes/weapons/models/sword.tscn")   ## the model (its parts, an Edge, a Muzzle marker at the tip; what burns in the group "burns", the metal it lights in "lit_from_inside", glass cells named Cells)
const LENGTH := 0.9   ## (hand to tip if the model has no Muzzle marker)

var _edge: StandardMaterial3D
var _length := LENGTH
var _trail: ImmediateMesh   ## (a friend's) the glowing arc while they swing: the same one yours leaves
var _trail_pts: Array = []  ## [inner, tip, age], world space

const TRAIL_TIME := 0.13   ## seconds the arc stays (as Sword.trail_time)


func _ready() -> void:
	if get_child_count() == 0:   # (a friend's: built here, casting a shadow)
		var m := build(self, BLADE_COLOR, EDGE_COLOR, true, true)
		_edge = m["edge"]
		_length = m["length"]
		_trail = ImmediateMesh.new()
		var tn := MeshInstance3D.new()
		tn.name = "Trail"
		tn.mesh = _trail
		tn.top_level = true
		tn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tn.material_override = trail_material()
		add_child(tn)


## Put the sword's parts into `into` (from `scene`, else scenes/weapons/models/sword.tscn: edit the model
## there), its blade (a plain-coloured one) and edge in these colours. Returns {"blade": its material (null: its metal
## keeps its own), "edge": the edge's material (both this sword's own), "length": hand to tip (metres: the Muzzle
## marker), "fires" / "iron": what burns and the metal it lights, "cells": the guard's glass cells (or null)}.
## muzzle: keep that marker (a friend's sword: where its effects start).
static func build(into: Node3D, blade_color: Color, edge_color: Color, shadow := false, muzzle := false, scene: PackedScene = null) -> Dictionary:
	var parts: Node3D = (scene if scene != null else PARTS).instantiate()
	var blade_node := parts.find_child("Blade", true, false) as MeshInstance3D
	var blade_src: Material = blade_node.material_override if blade_node != null and blade_node.material_override is StandardMaterial3D else null
	var edge_src: Material = (parts.find_child("Edge", true, false) as MeshInstance3D).material_override
	var blade_mat: StandardMaterial3D = null
	if blade_src != null:
		blade_mat = blade_src.duplicate() as StandardMaterial3D
		blade_mat.albedo_color = blade_color
	var edge_mat := edge_src.duplicate() as StandardMaterial3D
	edge_mat.albedo_color = edge_color
	edge_mat.emission = edge_color
	edge_mat.emission_enabled = true   # (its glow heats through emission; an unlit material's file doesn't keep this switch)
	var tip := parts.get_node_or_null("Muzzle") as Node3D
	var length := tip.position.y if tip != null else LENGTH
	var fires: Array[GeometryInstance3D] = []
	var iron: Array[GeometryInstance3D] = []
	var cells: GeometryInstance3D = parts.find_child("Cells", true, false) as GeometryInstance3D
	for n in parts.find_children("*", "MeshInstance3D", true, false):
		n.owner = null   # (its scene's root is gone: an owner left behind makes every add slow)
		var mi := n as MeshInstance3D
		if blade_src != null and mi.material_override == blade_src:
			mi.material_override = blade_mat
		elif mi.material_override == edge_src:
			mi.material_override = edge_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.is_in_group(&"burns"):
			fires.append(mi)
		elif mi.is_in_group(&"lit_from_inside"):
			iron.append(mi)
	for c in parts.get_children():
		parts.remove_child(c)
		c.owner = null
		if c == tip and not muzzle:
			c.free()
			continue
		into.add_child(c)
	parts.free()
	return {"blade": blade_mat, "edge": edge_mat, "length": length, "fires": fires, "iron": iron, "cells": cells}


func show_state(delta: float, _charge: float, busy: bool) -> void:
	if _edge != null:
		_edge.emission_energy_multiplier = 3.0 if busy else 1.6
	if _trail == null:
		return
	for p: Array in _trail_pts:
		p[2] = float(p[2]) + delta
	_trail_pts = _trail_pts.filter(func(p: Array) -> bool: return float(p[2]) < TRAIL_TIME)
	if busy and is_visible_in_tree():
		var xf := global_transform.orthonormalized()
		_trail_pts.append([xf * Vector3(0.0, _length * 0.3, 0.0), xf * Vector3(0.0, _length * 1.02, 0.0), 0.0])
	draw_trail(_trail, _trail_pts, TRAIL_TIME, EDGE_COLOR, 0.75)


## The slash arc's material (yours and friends').
static func trail_material() -> StandardMaterial3D:
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX   # additive vanished on the bright floors
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tm.vertex_color_use_as_albedo = true
	tm.no_depth_test = false
	return tm


## Draw the slash arc from its points ([inner, tip, age]): clear at the inside, bright at the tip, fading with age.
static func draw_trail(mesh: ImmediateMesh, pts: Array, life_t: float, col: Color, peak: float, white := 0.55) -> void:
	mesh.clear_surfaces()
	if pts.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p: Array in pts:
		var life := 1.0 - float(p[2]) / maxf(life_t, 0.01)
		mesh.surface_set_color(Color(col, 0.0))
		mesh.surface_add_vertex(p[0])
		mesh.surface_set_color(Color(col.lerp(Color.WHITE, white), life * life * peak))
		mesh.surface_add_vertex(p[1])
	mesh.surface_end()
