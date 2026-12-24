extends SceneTree
## Reads the game's own letters as dots, for the finer signs of the pixel look (the style letter, its word, the big number): signs.json, which
## letters.js draws the font from. Only needed again when the game gets another font. In a window (it draws them to read them):
##   "$GODOT" --path . -s tools/painted/signs.gd -- --lab-defaults

const OUT := "res://tools/painted/signs.json"
const CELL := 120          ## dots a letter has room for, both ways
const ACROSS := 9          ## letters in a row
const LINE := 90           ## the letters stand on this row of their cell
const KINDS := {           ## what they're for: [size, how much bolder, which letters]
	"tall": [63, 0.5, "ABCDEFGHIJKLMNOPQRSTUVWXYZ"],
	"word": [17, 0.35, "ABCDEFGHIJKLMNOPQRSTUVWXYZ"],
	"number": [21, 0.35, "0123456789.x/-+%"],
}


class Page extends Control:
	var font: Font
	var px := 60
	var signs := ""

	func _draw() -> void:
		for i in signs.length():
			draw_string(font, Vector2(_cell(i)) + Vector2(8, LINE), signs[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)


func _initialize() -> void:
	var out := {}
	for kind: String in KINDS:
		var page := Page.new()
		page.px = KINDS[kind][0]
		page.signs = KINDS[kind][2]
		var plain := (ThemeDB.fallback_font as FontFile).duplicate() as FontFile
		plain.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		plain.hinting = TextServer.HINTING_NORMAL
		plain.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		var heavy := FontVariation.new()
		heavy.base_font = plain
		heavy.variation_embolden = KINDS[kind][1]
		page.font = heavy
		var v := SubViewport.new()
		v.size = Vector2i(ACROSS, ceili(float(page.signs.length()) / ACROSS)) * CELL
		v.transparent_bg = true
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		page.size = v.size
		v.add_child(page)
		root.add_child(v)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		out[kind] = {}
		for i in page.signs.length():
			out[kind][page.signs[i]] = _dots(v.get_texture().get_image().get_region(Rect2i(_cell(i), Vector2i.ONE * CELL)))
		v.queue_free()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t") + "\n")
	f.close()
	quit()


# Where the letter with this number has its room on the page.
static func _cell(i: int) -> Vector2i:
	return Vector2i(i % ACROSS, floori(float(i) / ACROSS)) * CELL


# One letter: how far over the line it starts, and its rows ("#" = a dot).
func _dots(im: Image) -> Dictionary:
	var box := im.get_used_rect()
	var rows := PackedStringArray()
	for y in box.size.y:
		var row := ""
		for x in box.size.x:
			row += "#" if im.get_pixel(box.position.x + x, box.position.y + y).a > 0.5 else "."
		rows.append(row)
	return {"up": LINE - box.position.y, "rows": rows}
