extends SceneTree
## The last step of make.sh: takes in what was drawn (sheets) and laid flat (shapes) as files of the game: assets/textures/comic/WHO/PIECE.webp and assets/models/comic/WHO/PIECE.res.
## The materials (assets/materials/comic/WHO/PIECE.tres: the paints, yours to change) are never touched; a piece without one is said.
##   "$GODOT" --headless --path . -s res://tools/comic/drawings/into_game.gd -- --lab-defaults from=<make.sh's folder>
## The shape of an enemy that gets cut has its points in its file too (BodyCutter.points_of): read back from the graphics card, they'd stop the game as your sword first goes through it.
##   ... -- --lab-defaults points=1   only that, for the shapes there are
const SHEETS := "res://assets/textures/comic/"
const SHAPES := "res://assets/models/comic/"
const LOOKS := "res://assets/materials/comic/"
const GEAR := {"pistol_": "hand_cannon/", "hook_": "hook/", "ar_": "ar/"}   ## hands.js puts it in its names
const MOST := {"blade/steel": 2600, "sword/blade": 3400, "player/whole_body": 3000}   ## a bigger sheet is halved (dots); the rest: ENEMIES, YOURS
const ENEMIES := 2200
const YOURS := 1900
const TILES := 3000     ## what lies side by side on walls and floors
const HALL := 20000     ## (the Blade's hall is never halved)
const CUTTER := "res://scripts/fx/body_cutter.gd"
const KILLS := "res://resources/fx/kills/"

var from := ""


func _initialize() -> void:   # (not _init: BodyCutter needs the game's autoloads)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			from = a.trim_prefix("from=").trim_suffix("/") + "/"
	if from == "":
		if "points=1" in OS.get_cmdline_user_args():
			_all_points()
		quit()
		return
	for f: String in DirAccess.get_files_at(from):   # (the Blade's, and his hall's)
		var n := f.get_basename()
		if not f.ends_with(".png"):
			continue
		if n.begins_with("arena"):
			_sheet(from + f, "blade/hall/" + n, HALL, true)
		elif n == "hall_strokes":
			_sheet(from + f, "blade/hall/strokes", HALL, true)
		elif n.begins_with("hall_"):
			_sheet(from + f, "blade/hall/bare_" + n.trim_prefix("hall_"), TILES, true)
		else:
			_piece(from + n, "blade/" + n, ENEMIES, Mesh.ARRAY_TEX_UV2)
	for who: String in DirAccess.get_directories_at(from + "enemies"):
		for f: String in DirAccess.get_files_at(from + "enemies/" + who):
			if f.ends_with(".png"):
				_piece(from + "enemies/%s/%s" % [who, f.get_basename()], who + "/" + f.get_basename(), ENEMIES, Mesh.ARRAY_TEX_UV)
	for f: String in DirAccess.get_files_at(from + "hands"):
		if f.ends_with(".png"):
			_piece(from + "hands/" + f.get_basename(), _of_yours(f.get_basename()), YOURS, Mesh.ARRAY_TEX_UV2)
	for f: String in DirAccess.get_files_at(from + "you"):
		if f == "folds.png":
			_sheet(from + "you/folds.png", "player/folds", TILES, true)
		elif f.ends_with(".png"):
			_piece(from + "you/" + f.get_basename(), "player/" + f.get_basename(), TILES, Mesh.ARRAY_TEX_UV2)
	for f: String in DirAccess.get_files_at(from + "places"):
		if f.ends_with(".png"):
			_sheet(from + "places/" + f, "places/" + f.get_basename(), TILES, true)
	quit()


static func _of_yours(n: String) -> String:
	for pre: String in GEAR:
		if n.begins_with(pre):
			return GEAR[pre] + n.trim_prefix(pre)
	return ("sword/" if FileAccess.file_exists("res://assets/models/sword/%s.res" % n) else "player/") + n


func _piece(file: String, key: String, most: int, channel: int) -> void:
	var shrinks := _sheet(file + ".png", key, MOST.get(key, most))
	if FileAccess.file_exists(file + ".res"):
		_shape(file + ".res", key, channel, shrinks)
	if not FileAccess.file_exists(LOOKS + key + ".tres"):
		print("  it has no paints yet: make %s%s.tres (copy one that is like it, give it its sheet)" % [LOOKS.trim_prefix("res://"), key])


# A sheet: halved if it's bigger than `most`, else filled up to whole fours (what the graphics card packs). Returns how much smaller its place on the sheet got.
func _sheet(file: String, key: String, most: int, tiles := false) -> Vector2:
	var i := Image.load_from_file(file)
	var w := i.get_width()
	var h := i.get_height()
	var shrinks := Vector2.ONE
	i.clear_mipmaps()
	if maxi(w, h) > most:
		i.resize(maxi(roundi(w / 8.0), 1) * 4, maxi(roundi(h / 8.0), 1) * 4, Image.INTERPOLATE_TRILINEAR if tiles else Image.INTERPOLATE_LANCZOS)
	elif (w % 4 or h % 4) and tiles:
		i.resize(roundi(w / 4.0) * 4, roundi(h / 4.0) * 4, Image.INTERPOLATE_CUBIC)
	elif w % 4 or h % 4:
		var to := Vector2i(ceili(w / 4.0) * 4, ceili(h / 4.0) * 4)
		var filled := Image.create(to.x, to.y, false, i.get_format())
		for k in range(3, -1, -1):   # (its last dots go on to the edge)
			filled.blit_rect(i, Rect2i(0, 0, w, h), Vector2i(mini(k, to.x - w), mini(k, to.y - h)))
		shrinks = Vector2(w, h) / Vector2(to)
		i = filled
	if i.get_format() == Image.FORMAT_RGBA8 and i.detect_alpha() == Image.ALPHA_NONE:
		i.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute((SHEETS + key).get_base_dir())
	var path := SHEETS + key + ".webp"
	i.save_webp(path)   # (nothing is lost in it)
	if not FileAccess.file_exists(path + ".import"):
		FileAccess.open(path + ".import", FileAccess.WRITE).store_string("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\ncompress/mode=2\n" \
			+ "compress/high_quality=true\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n")
	print("%s %s" % [path.trim_prefix("res://"), i.get_size()])
	return shrinks


func _shape(file: String, key: String, channel: int, shrinks: Vector2) -> void:
	var m := load(file) as ArrayMesh
	var im := ImporterMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		if shrinks != Vector2.ONE and a[channel] != null:
			var uv: PackedVector2Array = a[channel]
			for k in uv.size():
				uv[k] *= shrinks
			a[channel] = uv
		var own := 0   # (how its extra numbers are kept)
		for b in 4:
			if a[Mesh.ARRAY_CUSTOM0 + b] != null:
				var at := Mesh.ARRAY_FORMAT_CUSTOM_BASE + b * Mesh.ARRAY_FORMAT_CUSTOM_BITS
				own |= ((m.surface_get_format(s) >> at) & Mesh.ARRAY_FORMAT_CUSTOM_MASK) << at
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_material(s) if m.get_surface_count() > 1 else null, m.surface_get_name(s), own)
	im.generate_lods(60.0, 25.0, [])
	var made := im.get_mesh()
	var games := "res://assets/models/%s.res" % key
	if ResourceLoader.exists(games):
		made.custom_aabb = (load(games) as Mesh).custom_aabb
	made.resource_name = key.get_file()
	if gets_cut(key.get_slice("/", 0)):
		load(CUTTER).points_of(made)
	DirAccess.make_dir_recursive_absolute((SHAPES + key).get_base_dir())
	ResourceSaver.save(made, SHAPES + key + ".res", ResourceSaver.FLAG_COMPRESS)


## Does a kill cut or burn this one's body (its KillLook)?
static func gets_cut(who: String) -> bool:
	var look: Resource = load(KILLS + who + ".tres") if ResourceLoader.exists(KILLS + who + ".tres") else null
	return look != null and (look.get("cut").enabled or look.get("burn").enabled or look.get("body") != null)


func _all_points() -> void:
	for who: String in DirAccess.get_directories_at(SHAPES):
		for f: String in DirAccess.get_files_at(SHAPES + who):
			if f.ends_with(".res") and gets_cut(who):
				var m := load(SHAPES + who + "/" + f) as ArrayMesh
				m.remove_meta(&"cut_points")
				load(CUTTER).points_of(m)
				ResourceSaver.save(m, SHAPES + who + "/" + f, ResourceSaver.FLAG_COMPRESS)
				print("%s/%s: %d points" % [who, f, m.get_meta(&"cut_points").reduce(func(n: int, s: Dictionary) -> int: return n + s["v"].size(), 0)])
