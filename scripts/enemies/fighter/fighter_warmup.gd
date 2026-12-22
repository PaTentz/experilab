class_name FighterWarmup
extends RefCounted
## What the first of a kind has to make (its sounds, its scene's parts, what its shots leave behind) is made ahead, so nothing stutters in
## the middle of a fight: as one comes into the game (Fighter._ready), or before any does (get_ready: EnemyGroup, as the level starts).

static var _made := {}   # FighterDef -> true: its sounds are made, or being made


## Everything a fighter of this scene will need is made now, for one that comes in later. (`with_def`: with this file instead of its own.)
static func get_ready(scene: PackedScene, with_def: FighterDef = null) -> void:
	var f := scene.instantiate() as Fighter
	if f == null:
		return
	if with_def != null:
		f.def = with_def
	f.find_parts()
	warm(f)
	for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null:   # (what burns away needs its triangles: read from the graphics card once, then kept)
			m.mesh.generate_triangle_mesh()
	f.free()


## What `f` needs starts being made (its parts found already: Fighter.find_parts).
static func warm(f: Fighter) -> void:
	if f.def == null:
		return
	_warm_shots(f.def)
	_warm_sounds(f)
	BodyCutter.warm(f)   # (so a blade can cut it in two without a stutter)


# What its shots leave on the floor starts reading (VolleyDef.warm), not as the first lands.
static func _warm_shots(def: FighterDef) -> void:
	var all: Array[MoveDef] = def.moves.duplicate()
	for ph in def.phases:
		if ph != null:
			all.append_array(ph.add_moves)
	for m in all:
		if m != null:
			for v in m.volleys + [m.at_your_dash]:
				if v != null:
					v.warm()


# Its file's sounds and its parts' (how it dies, its cord...): built on other threads, once for all of its kind.
static func _warm_sounds(f: Fighter) -> void:
	if _made.has(f.def):
		return
	_made[f.def] = true
	Sfx.warm(f.def)
	for pair: Array in f.lab_parts():
		Sfx.warm(pair[1])
