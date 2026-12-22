class_name SwordModel
extends WeaponModel
## The sword's look, the same for everyone: the script on the top node of a sword's scene. The game's is
## scenes/weapons/models/sword.tscn (its meshes: tools/bodies/sword.js): from the hand cannon's forge, a long straight
## blade of its blue-black metal split down its length round the same fire, pale plates down its spine, five glass cells
## in the guard (the guard meter). The old one, a katana-ish blade from boxes, is kept: kept/sword_plain.tscn (to use
## it: Sword > Look in Godot, Model). In your hands SwordView heats it with your speed; a friend's figure holds one whose
## edge flares while they swing.
##
## What a sword's scene holds (the blade runs along +Y from the hand, the origin; its edge faces +X):
##   - "Edge": the glowing edge. "Blade": the metal; a plain-coloured one takes Blade Color.
##   - "Hand" (a HandHold): where your hand holds it. "Muzzle" (a Marker3D): its tip.
##   - "Cells": the guard's glass cells.
##   - what burns is in the group "burns", the metal it lights in "lit_from_inside".

const BLADE_COLOR := Color(0.86, 0.9, 1.0)
const EDGE_COLOR := Color(0.75, 0.16, 0.06)   ## (embers: the old plain sword's was cyan, Color(0.3, 0.95, 1.0))
const LENGTH := 0.9       ## hand to tip, if it has no Muzzle marker
const TRAIL_TIME := 0.13  ## seconds a friend's arc stays (yours: Trail Time in the Lab)

var blade: StandardMaterial3D              ## its blade's own colour (null: the metal keeps its look)
var edge: StandardMaterial3D               ## its edge's (both this sword's own copies)
var fires: Array[GeometryInstance3D] = []  ## what burns in it
var iron: Array[GeometryInstance3D] = []   ## the metal that fire lights
var cells: GeometryInstance3D              ## the guard's glass cells (or null)
var hand: HandHold                         ## (null: it has none)
var length := LENGTH                       ## hand to tip (metres)

var _trail: SlashTrail                     ## a friend's: the arc while they swing, the same one yours leaves


func _ready() -> void:
	var metal := (find_child("Blade") as MeshInstance3D).material_override as StandardMaterial3D
	if metal != null:
		blade = metal.duplicate()
	var glow := (find_child("Edge") as MeshInstance3D).material_override as StandardMaterial3D
	edge = glow.duplicate()
	edge.emission_enabled = true   # (its glow heats through emission; an unlit material's file doesn't keep this switch)
	for part: MeshInstance3D in find_children("*", "MeshInstance3D"):
		if metal != null and part.material_override == metal:
			part.material_override = blade
		elif part.material_override == glow:
			part.material_override = edge
		if part.is_in_group(&"burns"):
			fires.append(part)
		elif part.is_in_group(&"lit_from_inside"):
			iron.append(part)
	cells = find_child("Cells") as GeometryInstance3D
	hand = get_node_or_null("Hand") as HandHold
	var tip := get_node_or_null("Muzzle") as Node3D
	if tip != null:
		length = tip.position.y
	paint(BLADE_COLOR, EDGE_COLOR)
	if _in_hand:
		_trail = SlashTrail.new(self, true)


func paint(blade_color: Color, edge_color: Color) -> void:
	if blade != null:
		blade.albedo_color = blade_color
	edge.albedo_color = edge_color
	edge.emission = edge_color


## (A friend's; yours is drawn by SwordView.)
func show_state(delta: float, _charge: float, busy: bool) -> void:
	edge.emission_energy_multiplier = 3.0 if busy else 1.6
	if _trail == null:
		return
	_trail.grow_old(delta, TRAIL_TIME)
	if busy and is_visible_in_tree():
		_trail.add(global_transform.orthonormalized(), length, 0.3)
	_trail.draw(TRAIL_TIME, EDGE_COLOR, 0.75)
