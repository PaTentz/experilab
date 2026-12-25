extends RefCounted
## The comic's version of the game's own shaders (docs/comic_look.md). Everything that isn't drawn by hand keeps the game's shader: its pictures, how it moves, what it
## glows in. Its last lines are what's new: flat paint, black dents, flat light. So the comic's version is written from the game's, by this, never by hand:
##   assets/shaders/X.gdshader                 -> assets/shaders/comic/world/X.gdshader       (surfaces.gd, city.gd; a file there without the line "Written by" is drawn by hand: left alone)
##   what moves an enemy that's drawn by hand  -> assets/shaders/comic/enemies/<kind>.gdshader   (enemies.gd)
##   plain materials (no shader of their own)  -> assets/shaders/comic/world/plain/, city_plain/, yours_plain/, shines_plain/
## It runs by itself when the game starts from the project and a shader was changed since (ComicWorld), or by hand:
##   godot --headless --path . -s res://tools/comic/write.gd -- --lab-defaults
const GAME := "res://assets/shaders/"
const OUT := "res://assets/shaders/comic/"
const Surfaces := preload("res://tools/comic/writer/surfaces.gd")
const City := preload("res://tools/comic/writer/city.gd")
const Enemies := preload("res://tools/comic/writer/enemies.gd")
## Light, smoke, blood in the air: they stay as the game has them, unless surfaces.gd or city.gd has words for them.
const EFFECTS := ["air_glass", "grandma_bulbs", "grandma_letters", "grandma_smoke", "ritual_fire", "tower_trail", "ash_sea", "blood_drop", "breath", "burn_flake", "candle_flame",
	"glass_pane", "light_beam", "steam", "condition_ring", "crack", "crack_light", "cut_face", "cut_slit_light", "fire", "flying_cut", "gaze_beam", "gaze_burn", "gaze_rays",
	"light_below", "light_shaft", "no_room", "outline", "sky", "sky_window", "soft_bullet", "soft_glow", "sooty_fire", "surface_marker", "updraft", "wall_cut", "wall_cut_air", "water",
	"way_in_hole", "way_in_light", "backdrop_blur", "blood_mark", "burn_away", "cut_slit", "gun_readout", "lava", "burnt_glass"]
## Whose a thing is, for the black line round it (kind.gdshaderinc): these are only ever an enemy's. The others that enemies and places both wear are told by ComicWorld, thing by thing.
const ENEMYS := ["choir_mouth", "cut_meat", "eel", "flesh", "hatchling", "hide"]
const VERTIGOS := ["bath_thing"]   ## (and who lives in VERTIGO; a lantern of the same stuff says it's the place's: metadata/whose = 0 on its node)
const KIND := "#include \"res://assets/shaders/comic/kind.gdshaderinc\"\n"
const OF_PLACE := "const float st_kind = KIND_PLACE;\n"
const IN_WORLD := ["level_stone"]   ## laid on the world, not on the thing (and everything in city/)
const SKIP := ["pixels/", "painted/", "comic/"]   ## other looks
const CALM := """	float st_b = dot(c, vec3(0.3, 0.6, 0.1));   // (a light colour over a whole floor would shout: paler, and not so light)
	c = mix(vec3(st_b), c, mix(1.0, 0.45, smoothstep(0.15, 0.55, st_b))) * mix(1.0, 0.40, smoothstep(0.10, 0.65, st_b));
	ALBEDO = c;"""   ## for plain materials
const CULL := ["cull_back", "cull_front", "cull_disabled"]
const SAYS := "// Written by tools/comic/writer from "

var problems: PackedStringArray = []
var _words := _of_mine()   # (this tool changed: all of it is written again)


## Writes what's missing or older than the game's shader. Says which files (all: every one).
func freshen(all := false) -> PackedStringArray:
	var wrote := PackedStringArray()
	for path: String in list():
		var from: String = list()[path]
		var is_now := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		if is_now != "" and not is_now.begins_with(SAYS):
			continue
		var mark := mark_of(from)
		if not all and is_now.contains("made from: " + mark):
			continue
		var made := make(path, from)
		if made == "":
			if is_now != "":
				DirAccess.remove_absolute(path)
				wrote.append(path)
			continue
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("%s%s: don't change it here. (made from: %s)\n%s" % [SAYS, from if from != "" else "nothing of the game's", mark, made])
		f.close()
		wrote.append(path)
	return wrote


var _list := {}
## Every file there should be -> the game's shader it's written from ("" = none).
func list() -> Dictionary:
	if _list.is_empty():
		_find(GAME)
		for kind: String in Enemies.KINDS:
			var moves: String = Enemies.KINDS[kind][1]
			_list[OUT + "enemies/" + kind + ".gdshader"] = GAME + moves + ".gdshader" if moves != "" else ""
		for cull: String in CULL:
			_list[OUT + "world/plain/" + cull + ".gdshader"] = ""
			_list[OUT + "world/yours_plain/" + cull + ".gdshader"] = ""
			_list[OUT + "world/shines_plain/" + cull + ".gdshader"] = ""
			for on: String in City.TILES.keys() + ["bare"]:
				_list[OUT + "world/city_plain/" + on + "_" + cull + ".gdshader"] = ""
	return _list


func _find(at: String) -> void:
	for f: String in DirAccess.get_directories_at(at):
		if not (at + f + "/").trim_prefix(GAME) in SKIP:
			_find(at + f + "/")
	for f: String in DirAccess.get_files_at(at):
		if f.ends_with(".gdshader"):
			_list[OUT + "world/" + (at + f).trim_prefix(GAME)] = at + f


## What tells one version of the game's shader from the next: its text with all it includes, and this tool's own.
func mark_of(from: String) -> String:
	return (_words + (whole(_read(from), false) if from != "" else "")).md5_text()


func _of_mine() -> String:
	var t := ""
	for f: String in ["writer", "surfaces", "city", "enemies"]:
		t += _read("res://tools/comic/writer/" + f + ".gd")
	return t


const OWN_LIGHT := "ROUGHNESS = clamp(st_v, 0.05, 1.0) * 0.48;"
const SHINES := """
		float st_glow = dot(glow.rgb, vec3(0.3, 0.6, 0.1));
		if (st_glow > 0.3 && st_glow > 0.7 * st_l) { ROUGHNESS = st_kind > 0.5 ? KIND_SHINES : 1.0; }   // (it shines by itself, the ring you can hook: the last pass gives it its own bright colour, and no line covers it)"""


## The text of this file ("": the game's shader stays as it is).
func make(path: String, from: String) -> String:
	var name := path.get_file().get_basename()
	if path.begins_with(OUT + "enemies/"):
		return _enemy(name, from)
	if path.begins_with(OUT + "world/plain/"):
		return _dress(PLAIN.replace("CULL", name).replace("	ALBEDO = c;", CALM), false, Surfaces, false, "uniform float st_kind = 0.0;\n").replace(OWN_LIGHT, OWN_LIGHT + SHINES)
	if path.begins_with(OUT + "world/yours_plain/"):   # (what's in your hands is drawn in front of the world: WeaponModel.draw_in_front)
		return _dress(PLAIN.replace("CULL", name).replace("void vertex() {", "instance uniform float in_front : instance_index(4) = 1.0;\nvoid vertex() {\n	Z_CLIP_SCALE = in_front;"), false, Surfaces, false, "const float st_kind = KIND_YOU;\n")
	if path.begins_with(OUT + "world/shines_plain/"):
		return SHINY.replace("CULL", name)
	if path.begins_with(OUT + "world/city_plain/"):
		for cull: String in CULL:
			if name.ends_with("_" + cull):
				return _city_plain(name.trim_suffix("_" + cull), cull)
	return _world(name, from)


func _world(name: String, from: String) -> String:
	var own := _read(from)
	if Enemies.WHOLE.has(name):   # (drawn by itself, no sheet: how it moves is the game's)
		var glass := name == "choir_glass"
		return "shader_type spatial;\nrender_mode %s;\n" % ("blend_mix, cull_disabled, depth_draw_opaque, ambient_light_disabled, fog_disabled" if glass else "cull_disabled, ambient_light_disabled") + ("" if glass else KIND) + _moves(name, own) + Enemies.WHOLE[name]
	if name == "water":
		return City.WATER
	if name == "player_coat":
		return _coat(own)
	if name == "burn_away":
		return _changed(own.get_slice(Surfaces.BURNS_FROM, 0), Surfaces.BURNS, name) + Surfaces.BURNS_END
	if City.AIR.has(name):
		return _changed(whole(own), City.AIR[name], name)
	if Surfaces.SWAPS.has(name):
		var c := _changed(own, Surfaces.SWAPS[name], name)
		return c + Surfaces.ENDS.get(name, "") if c != "" else ""
	if name in EFFECTS or name.begins_with("grid") or not own.contains("shader_type spatial;"):
		return ""
	if from.begins_with(GAME + "city/"):
		var c := whole(own)
		if City.FIRST.has(name):
			c = _changed(c, City.FIRST[name], name)
		var hand: String = City.HANDS.get(name, "city_wall")
		return _sheet(hand) + _pen(_dress(c, not name in City.MOVES, City, false, "instance uniform float st_kind : instance_index(15) = 2.0;\n" if name in VERTIGOS else OF_PLACE), hand, own.contains("UV2"))
	var tells := OF_PLACE if name in IN_WORLD or from.begins_with(GAME + "arcade/") else "instance uniform float st_kind : instance_index(15) = %s;\n" % ("2.0" if name in ENEMYS else "0.0")
	return _dress(own, name in IN_WORLD, Surfaces, name in IN_WORLD, tells)


# The coat's own shader moves it (wind, his thighs, the floor); only its colours are new.
func _coat(own: String) -> String:
	var a := own.find("// In your own view (BodyLegs)")
	var b := own.find("void fragment()")
	if a < 0 or b < 0:
		_problem("player_coat: where it moves isn't where it was")
		return ""
	return "shader_type spatial;\nrender_mode ambient_light_disabled, cull_disabled;\nvarying vec3 at;\nvarying vec3 way;\n" + KIND + "#include \"res://assets/shaders/comic/yours/coat.gdshaderinc\"\n#include \"res://assets/shaders/comic/yours/blood.gdshaderinc\"\n" \
		+ _into(own.substr(a, b - a), "vertex", "\n	st_on = VERTEX;", "") + """
void fragment() {
	if (torn(UV, COLOR.r) > 0.5) { discard; }
	float left, strokes;
	vec3 c = cloth(UV, COLOR, !FRONT_FACING || COLOR.b > 0.5, left, strokes);
	st_bloodied(c);
	st_strokes = strokes;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	put(ALBEDO, ROUGHNESS, c, left, abs(dot(NORMAL, VIEW)));
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}
"""


func _enemy(kind: String, from: String) -> String:
	var k: Array = Enemies.KINDS[kind]
	var moves := _into(_moves(from.get_file().get_basename(), _read(from)), "vertex", "\n\tst_on = VERTEX;\n\tst_out = NORMAL;", "") if from != "" else ""
	var wounded := kind != "earth"   # (what you do to it shows; the broken floor round one isn't it)
	return "shader_type spatial;\nrender_mode cull_disabled, ambient_light_disabled;\n" + KIND + (Enemies.WOUNDS if wounded else "") + moves \
		+ Enemies.HEAD + "".join((k[0] as Array).map(func(p: String) -> String: return Enemies.PAINT[p])) \
		+ Enemies.TAIL.replace("HUE", str(k[2])).replace("WOUNDED", "st_wounded(c, left);" if wounded else "").replace("WHOSE", "KIND_ENEMY" if wounded else "KIND_PLACE")


# The game's own code of a shader, up to its colours: what it's told and how it moves.
func _moves(name: String, own: String) -> String:
	var out := PackedStringArray()
	for line: String in own.get_slice("void fragment()", 0).split("\n"):
		if not line.begins_with("shader_type") and not line.begins_with("render_mode"):
			out.append(line)
	var c := "\n".join(out)
	return c.replace("UV.x", "(VERTEX.x + VERTEX.z)").replace("UV.y", "VERTEX.y") if name == "wedding_cloth" else c   # (its sheet's places jump at every seam: cloth would tear there)


# A plain material in VERTIGO: with the strokes of what it's made of.
func _city_plain(hand: String, cull: String) -> String:
	hand = "" if hand == "bare" else hand
	var c := PLAIN.replace("CULL", cull).replace("	ALBEDO = c;", "	c *= mix(1.0, 0.30, smoothstep(0.05, 0.60, dot(c, vec3(0.3, 0.6, 0.1))));   // (made for the game's dim light)\n	ALBEDO = c;")
	c = _pen(_dress(c, hand != "", City, false, "uniform float st_kind = 0.0;\n"), hand, false).replace("mix(1.18, 0.92,", "mix(1.0, 0.92,").replace("mix(0.70, 1.30,", "mix(0.90, 1.10,")
	if hand == "park_grass":   # (real grass stands on it: none drawn on the ground)
		c = c.replace("vec4 st_t = texture(st_sheet, st_p);", "vec4 st_t = texture(st_sheet, st_p) * vec4(0.0, 0.0, 1.0, 1.0);")
	return _sheet(hand) + c


# Which picture it reads if its material has none (ComicWorld hands it over).
func _sheet(hand: String) -> String:
	return "// sheet: st_sheet = %s\n" % hand if hand != "" else ""


func _pen(c: String, hand: String, block: bool) -> String:
	return c.replace("vec3 st_n = NORMAL;", "vec3 st_n = NORMAL;\n	float st_more = 0.0;").replace("STROKES", str(hand != "")).replace("TILE", "%.1f" % City.TILES.get(hand, 8.0)).replace("BLOCK", str(block)).replace("SUN", "vec3(0.45, 0.60, 0.66)")


## Its text with what it includes written out, and (flat) the soft dirt made flat.
func whole(c: String, flat := true) -> String:
	var r := RegEx.create_from_string("#include \"([^\"]+)\"")
	var had := {}
	var hit := r.search(c)
	while hit != null:
		var from := hit.get_string(1)
		c = c.substr(0, hit.get_start()) + ("" if had.has(from) else _read(from)) + c.substr(hit.get_end())
		had[from] = true
		hit = r.search(c)
	return c.replace(City.FBM, City.FLAT_FBM) if flat else c


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r\n", "\n")


# A list of [this, becomes this]; a whole new shader if it's one text.
func _changed(c: String, to: Variant, name: String) -> String:
	if to is String:
		return to
	for pair: Array in to:
		if not c.contains(pair[0]):
			_problem("%s: no '%s' in it any more" % [name, pair[0]])
			return ""
		c = c.replace(pair[0], pair[1])
	return c


func _problem(what: String) -> void:
	problems.append(what)
	push_warning("The comic's version of a shader can't be written (tools/comic/writer/): " + what)


# `by`: surfaces.gd or city.gd. Its SURFACE_END goes at the end of what the game's shader does with a pixel, its LIGHT takes the light's place. `tells`: where it's told whose it is.
func _dress(c: String, in_world: bool, by: GDScript, rock := false, tells := OF_PLACE) -> String:
	c = c.replace("specular_schlick_ggx", "blend_mix")
	if RegEx.create_from_string("uniform \\w+ light\\b").search(c) != null:   # (a number of its own with the name of the function)
		c = RegEx.create_from_string("\\blight\\b(?!\\s*\\()").sub(c, "lite_", true)
	var at := c.find("shader_type spatial;") + 20
	var place := "\n\t{ // where on the thing (metres, its own space or the world's)\n"
	if in_world:
		place += "\t\tbool st_own = %s;\n" % ("rides > 0.5" if c.contains("instance uniform float rides") else "false")
		place += "\t\tst_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n\t\tst_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);\n"
	else:
		place += "\t\tvec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));\n\t\tst_at = VERTEX * st_big;\n\t\tst_way = NORMAL;\n"
	c = _into(c, "vertex", "", place + "\t}\n")
	c = _into(c, "fragment", "\n\tvec3 st_n = NORMAL;\n", (by.get("SURFACE_END") as String).replace("IN_WORLD", str(in_world)).replace("ROCK", str(rock)))
	return (c + "\n" + (by.get("LIGHT") as String)).insert(at, "\n" + KIND + tells + "varying vec3 st_at;\nvarying vec3 st_way;\nvarying vec3 st_look;\n" + (by.get("SURFACE_HEAD") as String))


# Puts text at the beginning and the end of a function (comments don't count when looking for its last bracket).
func _into(c: String, what: String, first: String, last: String) -> String:
	var hit := RegEx.create_from_string("void\\s+" + what + "\\s*\\(\\s*\\)\\s*\\{").search(c)
	if hit == null:
		return c + "\nvoid %s() {%s%s}\n" % [what, first, last]
	var i := hit.get_end()
	var deep := 1
	while i < c.length() and deep > 0:
		var two := c.substr(i, 2)
		if two == "//":
			i = c.find("\n", i)
			continue
		if two == "/*":
			i = c.find("*/", i) + 2
			continue
		if c[i] == "{":
			deep += 1
		elif c[i] == "}":
			deep -= 1
		i += 1
	return c.substr(0, hit.get_end()) + first + c.substr(hit.get_end(), i - 1 - hit.get_end()) + last + c.substr(i - 1)


## Stands in for a plain material (StandardMaterial3D): what of it counts, by ComicWorld.
const PLAIN := """shader_type spatial;
render_mode CULL;
uniform vec4 colour : source_color = vec4(1.0);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_from = vec3(0.0);
uniform bool three_sides = false;
uniform bool in_the_world = false;
uniform bool by_vertex = false;
uniform bool vertex_srgb = false;
uniform float rough = 1.0;
uniform float metal = 0.0;
uniform vec4 glow : source_color = vec4(0.0);
varying vec3 pl_at;
varying vec3 pl_way;
void vertex() {
	pl_at = in_the_world ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
	pl_way = in_the_world ? normalize(mat3(MODEL_MATRIX) * NORMAL) : NORMAL;
	UV = UV * uv_scale.xy + uv_from.xy;
}
void fragment() {
	vec3 c = colour.rgb;
	if (three_sides) {
		vec3 w = pow(abs(normalize(pl_way)), vec3(6.0));
		w /= w.x + w.y + w.z;
		vec3 p = pl_at * uv_scale + uv_from;
		c *= texture(picture, p.zy).rgb * w.x + texture(picture, p.xz).rgb * w.y + texture(picture, p.xy).rgb * w.z;
	} else {
		c *= texture(picture, UV).rgb;
	}
	if (by_vertex) {
		vec3 v = COLOR.rgb;
		c *= vertex_srgb ? mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045))) : v;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow.rgb;
}
"""

## ...and for one no light falls on (sparks, the edge of your sword): as it is, but it says whose it is.
const SHINY := """shader_type spatial;
render_mode unshaded, CULL;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform vec4 colour : source_color = vec4(1.0);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_from = vec3(0.0);
uniform bool by_vertex = false;
uniform bool vertex_srgb = false;
uniform float st_kind = 0.0;
instance uniform float in_front : instance_index(4) = 1.0;
void vertex() {
	Z_CLIP_SCALE = in_front;
	UV = UV * uv_scale.xy + uv_from.xy;
}
void fragment() {
	vec3 c = colour.rgb * texture(picture, UV).rgb;
	if (by_vertex) {
		vec3 v = COLOR.rgb;
		c *= vertex_srgb ? mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045))) : v;
	}
	ALBEDO = c;
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(st_kind, normalize(NORMAL));
}
"""
