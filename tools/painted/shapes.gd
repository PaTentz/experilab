extends SceneTree
## Reads the shapes that get painted for the pixel look: the Blade's body, and what's in your hands (arms, sword, hand cannon), into .godot/painted/
## for blade.js and hands.js. Only reads the game's files. Again when one of those shapes is remade:
##   "$GODOT" --headless --path . -s tools/painted/shapes.gd -- --lab-defaults

const OUT := "res://.godot/painted/"
const BLADE := "res://assets/models/blade/"
const HANDS: Array[String] = ["res://scenes/weapons/models/sword.tscn", "res://scenes/player/body/arm_right.tscn", "res://scenes/player/body/arm_left.tscn",
	"res://scenes/weapons/models/pistol_hands.tscn"]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var f := FileAccess.open(OUT + "blade.bin", FileAccess.WRITE)
	for file in DirAccess.get_files_at(BLADE):
		if file.ends_with(".res"):
			_store(f, file.trim_suffix(".res"), "", load(BLADE + file) as Mesh, 0)
	f = FileAccess.open(OUT + "hands.bin", FileAccess.WRITE)
	var had := {}
	for path in HANDS:
		var scene := (load(path) as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for s in m.mesh.get_surface_count() if m.mesh != null else 0:
				var key := "%s|%d" % [m.mesh.resource_path, s]
				if had.has(key):
					continue
				had[key] = true
				var made := m.material_override if m.material_override != null else m.get_active_material(s)
				_store(f, key, made.resource_path.get_file().get_basename() if made != null else "", m.mesh, s)
		scene.free()
	quit()


# One surface: its name, what it's made of, how many corners and numbers, then place, normal and colour of each corner, and the triangles.
func _store(f: FileAccess, name: String, made: String, mesh: Mesh, surface: int) -> void:
	var a := mesh.surface_get_arrays(surface)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var out: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	if a[Mesh.ARRAY_COLOR] != null:
		colors = a[Mesh.ARRAY_COLOR]
	else:
		colors.resize(at.size())
		colors.fill(Color(0, 1, 0, 0))
	var corners := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] != null:
		corners = a[Mesh.ARRAY_INDEX]
	else:
		corners.append_array(range(at.size()))
	f.store_pascal_string(name)
	f.store_pascal_string(made)
	f.store_32(at.size())
	f.store_32(corners.size())
	for i in at.size():
		for v: float in [at[i].x, at[i].y, at[i].z, out[i].x, out[i].y, out[i].z, colors[i].r, colors[i].g, colors[i].b, colors[i].a]:
			f.store_float(v)
	f.store_buffer(corners.to_byte_array())
