extends RefCounted
## All pictures, letters and colours. Everything is drawn on one 640x360 picture, on whole pixels, in the game's palette.

const ART := "res://prototypes/ritual_loop/art/"
const R = preload("res://prototypes/ritual_loop/data/runes.gd")

const BLACK := Color("060406")
const INK := Color("1a1518")
const GREY := Color("6b5f5c")
const PALE := Color("d9ccb8")
const WHITE := Color("fff8e6")
const BLOOD := Color("c93a22")
const DARK_BLOOD := Color("560d0e")
const GOLD := Color("dca42c")
const FIRE := Color("ff8a0a")
const GREEN := Color("6f9c3a")
const BLUE := Color("6197d4")
const PURPLE := Color("9a64c4")
const FAM := [Color("ef5a3a"), Color("8fc0f0"), Color("ffb030"), Color("cb8ff0"), Color("a8e060"), Color("f06a94")]

static var small: FontFile
static var bold: FontFile
static var _tex := {}
static var _at := {}
static var _icons := {}


static func ready() -> void:
	if small != null:
		return
	small = load(ART + "font/PixelOperator8.ttf")
	bold = load(ART + "font/PixelOperator8-Bold.ttf")
	for f: FontFile in [small, bold]:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		f.generate_mipmaps = false


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(ART + name + ".png")
	return _tex[name]


## Where each pose sits on a sheet: {"size": [w, h], "at": {pose: [x, y, w, h, off_x, off_y]}}
static func sheet(name: String) -> Dictionary:
	if not _at.has(name):
		var j: JSON = load(ART + name + ".json")
		_at[name] = j.data
	return _at[name]


static func size(name: String) -> Vector2:
	var s: Array = sheet(name)["size"]
	return Vector2(s[0], s[1])


static func has(name: String, pose: String) -> bool:
	return sheet(name)["at"].has(pose)


## Draw one pose with its picture's middle at c.
static func put(on: CanvasItem, name: String, pose: String, c: Vector2, tint := Color.WHITE, flip := false) -> void:
	var s := sheet(name)
	if not s["at"].has(pose):
		return
	var a: Array = s["at"][pose]
	var full := Vector2(s["size"][0], s["size"][1])
	var at := (c - full * 0.5).floor() + Vector2(a[4], a[5])
	var r := Rect2(at, Vector2(a[2], a[3]))
	if flip:
		r.position.x = floorf(c.x - full.x * 0.5) + full.x - a[4] - a[2]
		r.size.x = -r.size.x
	on.draw_texture_rect_region(tex(name), r, Rect2(a[0], a[1], a[2], a[3]), tint)


static func rune(on: CanvasItem, r: int, c: Vector2, tint := Color.WHITE) -> void:
	put(on, "runes", R.key(r) + ("_c" if r >= R.CARVED and r < R.CURSE else ""), c, tint)


# ------------------------------------------------------------------ letters
static func width(t: String, size_ := 8, fat := false) -> int:
	return int((bold if fat else small).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x)


## Letters with a hard shadow. at: the left end of the line, top. align: 0 left, 1 middle, 2 right.
static func say(on: CanvasItem, t: String, at: Vector2, col := PALE, size_ := 8, align := 0, fat := false, shadow := true) -> void:
	var f := bold if fat else small
	var p := at.floor()
	if align > 0:
		p.x -= floorf(width(t, size_, fat) * (0.5 if align == 1 else 1.0))
	p.y += size_ - (1 if size_ == 8 else 2)
	if shadow:
		@warning_ignore("integer_division")
		var d := size_ / 8
		on.draw_string(f, p + Vector2(d, d), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, BLACK)
	on.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, col)


static func lines(t: String, w: int, size_ := 8, fat := false) -> PackedStringArray:
	var out := PackedStringArray()
	for para in t.split("\n"):
		var line := ""
		for word in para.split(" "):
			var next := word if line == "" else line + " " + word
			if width(next, size_, fat) > w and line != "":
				out.append(line)
				line = word
			else:
				line = next
		out.append(line)
	return out


## Wrapped lines; returns the height used.
static func para(on: CanvasItem, t: String, at: Vector2, w: int, col := PALE, size_ := 8, align := 0, fat := false, gap := 2) -> int:
	var y := 0
	for l in lines(t, w, size_, fat):
		say(on, l, at + Vector2(0 if align == 0 else (w * 0.5 if align == 1 else float(w)), y), col, size_, align, fat)
		y += size_ + gap
	return y


# ------------------------------------------------------------------ boxes
## A stone-and-iron panel, the way dialogs looked.
static func panel(on: CanvasItem, r: Rect2, fill := Color("1c1416"), lit := Color("917058"), dark := Color("2c1a0c")) -> void:
	on.draw_rect(r.grow(3), BLACK)
	on.draw_rect(r.grow(2), dark)
	on.draw_rect(Rect2(r.position - Vector2(2, 2), Vector2(r.size.x + 3, 1)), lit)
	on.draw_rect(Rect2(r.position - Vector2(2, 2), Vector2(1, r.size.y + 3)), lit)
	on.draw_rect(r, BLACK)
	on.draw_rect(r.grow(-1), fill)
	for c in [Vector2(-1, -1), Vector2(r.size.x - 1, -1), Vector2(-1, r.size.y - 1), Vector2(r.size.x - 1, r.size.y - 1)]:
		on.draw_rect(Rect2(r.position + c, Vector2(2, 2)), GOLD)


static var watch := false          # tests: remember every button whose words don't fit
static var tight := {}


static func button(on: CanvasItem, r: Rect2, t: String, hot: bool, off := false, size_ := 8) -> void:
	if watch and width(t, size_, true) > r.size.x - 4:
		tight[t] = [width(t, size_, true), r.size.x]
	on.draw_rect(r.grow(1), BLACK)
	on.draw_rect(r, Color("33201a") if not hot else Color("560d0e"))
	on.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color("917058") if not hot else Color("ef7a4a"))
	on.draw_rect(Rect2(r.position, Vector2(1, r.size.y)), Color("917058") if not hot else Color("ef7a4a"))
	on.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color("160c08"))
	say(on, t, r.position + Vector2(r.size.x * 0.5, (r.size.y - size_) * 0.5), GREY if off else (WHITE if hot else PALE), size_, 1, true)


# ------------------------------------------------------------------ little signs, drawn by hand, 11x11
const SIGNS := {
	"hit": ["#.........#", "##.......##", ".##.....##.", "..##...##..", "...##.##...", "....###....", "...##.##...", ".#.#...#.#.", "..##...##..", ".##.#.#.##.", "#.........#"],
	"slam": ["..#######..", ".#########.", ".#########.", ".#########.", "..#######..", "....###....", "....###....", "....###....", "....###....", "....###....", "....###...."],
	"many": ["#...#...#..", "##..##..##.", "##..##..##.", "##..##..##.", "#...#...#..", "...........", "..#...#...#", ".##..##..##", ".##..##..##", ".##..##..##", "..#...#...#"],
	"guard": ["###########", "#.........#", "#.#######.#", "#.#######.#", "#.#######.#", "#.#######.#", ".#.#####.#.", ".#.#####.#.", "..#.###.#..", "...#...#...", "....###...."],
	"rust": [".....#.....", "....###....", "...#####...", "..#######..", "..##.####..", "..#.#####..", "..#.#####..", "..#######..", "...#####...", "....###....", "..........."],
	"nail": ["..#######..", "..#######..", "....###....", "....###....", "....###....", "....###....", "....###....", "....###....", ".....#.....", ".....#.....", ".....#....."],
	"curse": ["...#####...", "..#######..", ".##.###.##.", ".#...#...#.", ".##.###.##.", ".####.####.", "..##...##..", "...#####...", "...#.#.#...", "...#.#.#...", "..........."],
	"steal": ["..#.#.#....", "..#.#.#.#..", "..#.#.#.#..", "..#.#.#.#..", "#.#######..", "##########.", ".#########.", "..########.", "..#######..", "...#####...", "...#####..."],
	"leech": [".....#.....", "....###....", "....###....", "...#####...", "..#######..", ".#########.", ".###.#####.", ".##.######.", "..#.#####..", "...#####...", "..........."],
	"rest": ["#####......", "...#.......", "..#........", ".#...####..", "#####..#...", "......#....", ".....####..", "........###", ".........#.", "........#..", "........###"],
	"egg": ["....###....", "...#####...", "..#######..", "..#######..", ".##.#####..", ".##.######.", ".#.#######.", ".#########.", "..#######..", "...#####...", "..........."],
	"turn": ["....####...", "..##....##.", ".#........#", ".#.........", "#####......", ".###....#..", "..#....###.", "......#####", "#........#.", ".##....##..", "...####...."],
	"hooks": ["#.......#..", "##.....##..", ".##...##...", "..##.##....", "...###.....", "..##.##....", ".##...##.#.", "##.....####", "#.......###", ".......####", "..........."],
	"eat": ["###########", "##.##.##.##", "#...#....##", "...........", "...........", "...........", "...........", "...........", "#...#....##", "##.##.##.##", "###########"],
	"copy": ["#######....", "#.....#....", "#.....#....", "#.....#....", "#...#######", "#...#.....#", "#####.....#", "....#.....#", "....#.....#", "....#.....#", "....#######"],
	"rite": [".....#.....", "....###....", "....###....", "###########", ".#########.", "..#######..", "..#######..", "..###.###..", ".###...###.", ".#.......#.", "..........."],
	"mute": ["...........", "..#######..", ".#########.", "###########", "#.#.#.#.#.#", "###########", "#.#.#.#.#.#", "###########", ".#########.", "..#######..", "..........."],
	"heart": ["..##...##..", ".####.####.", "###########", "###########", "###########", ".#########.", "..#######..", "...#####...", "....###....", ".....#.....", "..........."],
	"burn": [".....#.....", "....##.....", "....##..#..", "...####.#..", "..######.#.", ".##########", ".####.#####", "####..#####", "###....####", ".##....###.", "..###.###.."],
	"anger": ["....###....", "...#####...", "..#######..", ".##.###.##.", ".#...#...#.", ".##.###.##.", ".#########.", "..##.#.##..", "..#######..", "...#####...", "..........."],
	"lock": ["...#####...", "..##...##..", "..#.....#..", "..#.....#..", ".#########.", ".####.####.", ".###...###.", ".####.####.", ".####.####.", ".#########.", "..........."],
	"unknown": ["...#####...", "..##...##..", "..##...##..", ".......##..", "......##...", ".....##....", ".....##....", "...........", ".....##....", ".....##....", "..........."],
	"step": ["...........", ".##........", ".####......", ".######....", ".########..", ".#########.", ".########..", ".######....", ".####......", ".##........", "..........."],
	"crown": ["...........", "#....#....#", "##..###..##", "##..###..##", "###.###.###", "###########", "###########", "###########", "...........", "###########", "..........."],
	"skull": ["..#######..", ".#########.", "###########", "##..###..##", "##..###..##", "####.#.####", ".####.####.", "..#######..", "..#.#.#.#..", "..#.#.#.#..", "..........."],
}


static func icon(on: CanvasItem, name: String, at: Vector2, col := PALE, shadow := true) -> void:
	if not _icons.has(name):
		var img := Image.create_empty(11, 11, false, Image.FORMAT_RGBA8)
		var rows: Array = SIGNS.get(name, SIGNS["unknown"])
		for y in 11:
			for x in 11:
				if rows[y][x] == "#":
					img.set_pixel(x, y, Color.WHITE)
		_icons[name] = ImageTexture.create_from_image(img)
	var p := at.floor()
	if shadow:
		on.draw_texture(_icons[name], p + Vector2(1, 1), BLACK)
	on.draw_texture(_icons[name], p, col)


# ------------------------------------------------------------------ the pointer: a skull that points
const POINTER := ["ww..............", "wbww............", "wbbbww..........", ".wbbbbww........", ".wbbwwwwww......", "..wwwwwwwwww....", "..wwwwwwwwwww...", "...wbbwwwbbww...", "...wbbbwbbbww...",
	"...wwbwwwbwww...", "....wwwbwwwww...", ".....wwwwwww....", "......wbwbw.....", "......wbwbw.....", "................"]
static var _pointer: ImageTexture


static func pointer(on: CanvasItem, at: Vector2) -> void:
	if _pointer == null:
		var img := Image.create_empty(18, 17, false, Image.FORMAT_RGBA8)
		for pass_ in 2:
			for y in POINTER.size():
				for x in POINTER[y].length():
					if POINTER[y][x] != ".":
						if pass_ == 0:
							for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(2, 1), Vector2i(1, 2)]:
								img.set_pixel(x + d.x, y + d.y, BLACK)
						else:
							img.set_pixel(x + 1, y + 1, Color("f2e6c8") if POINTER[y][x] == "w" else Color("8f1a14"))
		_pointer = ImageTexture.create_from_image(img)
	on.draw_texture(_pointer, at.floor() - Vector2(1, 1))
