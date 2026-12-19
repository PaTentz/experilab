extends "res://prototypes/ritual_loop/view/screen.gd"
## Before a night: which ring, how deep, and (if you like) which exact night.

var ring_i := 0
var depth := 0
var seed_ := ""


func open() -> void:
	g.music("title")
	ring_i = clampi(int(g.me["last_setup"][0]), 0, 5)
	if not _has(ring_i):
		ring_i = 0
	depth = clampi(int(g.me["last_setup"][1]), 0, _most())


func _has(i: int) -> bool:
	return N.RINGS[i]["key"] in g.me["rings"]


## The deepest you may go with this ring.
func _most() -> int:
	return clampi(int(g.me["depth"].get(N.RINGS[ring_i]["key"], 0)), 0, 12)


func draw(on: CanvasItem) -> void:
	on.draw_texture(Pic.tex("title"), Vector2.ZERO, Color(0.32, 0.30, 0.32))
	Pic.say(on, "WHICH RING?", Vector2(320, 12), Pic.GOLD, 24, 1, true)
	for i in 6:
		var r := Rect2(17 + (i % 3) * 204, 46 + (i / 3) * 92, 198, 86)
		var d: Dictionary = N.RINGS[i]
		var ok := _has(i)
		var hot := spot(r, d["name"], _pick.bind(i) if ok else Callable(), "", true)
		var on_ := i == ring_i
		Pic.panel(on, r, Color("560d0e") if on_ else (Color("33201a") if hot else Color("1c1416")), Pic.GOLD if on_ else Color("917058"))
		if ok:
			little(on, d["shape"], d["ring"], r.position + Vector2(40, 46), 0.2)
			Pic.say(on, d["name"], r.position + Vector2(82, 8), Pic.WHITE if on_ else Pic.PALE, 8, 0, true)
			Pic.para(on, d["text"], r.position + Vector2(82, 22), 112, Pic.PALE)
			var m := int(g.me["depth"].get(d["key"], 0))
			if m > 0:
				Pic.say(on, "beat difficulty %d" % (m - 1), r.position + Vector2(82, 74), Pic.GOLD)
		else:
			Pic.icon(on, "lock", r.position + Vector2(94, 22), Pic.GREY)
			Pic.say(on, d["by"], r.position + Vector2(99, 44), Pic.GREY.lightened(0.3), 8, 1)
	# how deep
	Pic.say(on, "HOW HARD?", Vector2(17, 240), Pic.GOLD, 16, 0, true)
	var most := _most()
	button(on, Rect2(17, 262, 20, 20), "<", _deeper.bind(-1), "", depth <= 0, 16)
	button(on, Rect2(220, 262, 20, 20), ">", _deeper.bind(1), "" if depth < most else "Survive with this ring to make it harder.", depth >= most, 16)
	Pic.say(on, "%d" % depth, Vector2(128, 262), Pic.WHITE, 16, 1, true)
	Pic.say(on, N.DEPTHS[depth]["name"], Vector2(17, 288), Pic.BLOOD.lightened(0.2), 8, 0, true)
	for i in range(maxi(0, depth - 3), depth + 1):
		Pic.say(on, N.DEPTHS[i]["text"], Vector2(17, 300 + (i - maxi(0, depth - 3)) * 11), Pic.PALE if i == depth else Pic.GREY.lightened(0.2))
	if depth > 3:
		Pic.say(on, "...and all the ones before.", Vector2(17, 344), Pic.GREY)
	# which night
	Pic.say(on, "NIGHT NUMBER", Vector2(330, 240), Pic.GOLD, 16, 0, true)
	Pic.panel(on, Rect2(332, 264, 110, 18))
	Pic.say(on, seed_ + ("_" if int(t * 3.0) % 2 == 0 and seed_.length() < 6 else ""), Vector2(338, 265), Pic.WHITE, 16, 0, true)
	if seed_ == "":
		Pic.say(on, "any", Vector2(352, 269), Pic.GREY)
	Pic.para(on, "Type a number to play that exact night: same map, same creatures, same runes. Leave it empty for a new one.", Vector2(330, 290), 200, Pic.GREY.lightened(0.3))
	button(on, Rect2(532, 262, 92, 40), "BEGIN", _begin, "", false, 16)
	button(on, Rect2(532, 312, 92, 18), "BACK", func(): g.show_screen("title"))


func line_at() -> Rect2:
	return Rect2(250, 346, 380, 12)


func _pick(i: int) -> void:
	ring_i = i
	depth = mini(depth, _most())


func _deeper(d: int) -> void:
	depth = clampi(depth + d, 0, _most())


func _begin() -> void:
	g.new_night(ring_i, depth, int(seed_))


func typed(c: String) -> bool:
	if c >= "0" and c <= "9":
		if seed_.length() < 6:
			seed_ += c
			g.play("type")
		return true
	return false


func key(k: int) -> bool:
	match k:
		KEY_BACKSPACE:
			seed_ = seed_.left(-1)
			return true
		KEY_ESCAPE:
			g.show_screen("title")
			return true
		KEY_ENTER, KEY_KP_ENTER:
			if not g.by_keys:
				_begin()
				return true
	return false
