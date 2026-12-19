extends "res://prototypes/ritual_loop/view/screen.gd"
## The way down, tattooed on somebody's back. You see all of it; you choose the next room.

const INK_ := Color("2c1a2a")
const ABOUT := {
	"event": ["SOMETHING STRANGE", "Not a fight. Probably. You get a choice."],
	"rest": ["A BED", "Sleep to heal, or carve a rune to make it stronger."],
	"butcher": ["THE BUTCHER", "He sells runes and charms, and works on your own. You pay in blood."],
}
var going := -1
var going_t := 0.0


func open() -> void:
	g.music("map")


func where(l: int, i: int) -> Vector2:
	var n: int = g.run.map[l].size()
	return Vector2(112 + l * 104, 162 + (i - (n - 1) * 0.5) * 61 + [0, 5, -4, 3, 0][l]).round()


func line_at() -> Rect2:
	return Rect2(70, 286, 500, 24)


func draw(on: CanvasItem) -> void:
	on.draw_texture(Pic.tex("map"), Vector2.ZERO)
	var run = g.run
	_ink(on, "LEVEL %d:  %s" % [run.circle, g.PLACES[run.place() - 1]], Vector2(320, 42), 16, 1)
	var om: Dictionary = N.OMENS[run.omen]
	_ink(on, om["name"] + ". " + om["text"], Vector2(320, 62), 8, 1)
	# the ways
	for l in run.map.size() - 1:
		for i in run.map[l].size():
			for j: int in run.map[l][i]["to"]:
				var a := where(l, i)
				var b := where(l + 1, j)
				var open_: bool = l == run.layer and i == run.spot
				var been: bool = l < run.layer and _been(l, i) and _been(l + 1, j)
				_dots(on, a, b, Color("8f1a14") if open_ or been else Color(INK_, 0.55), 2 if open_ else 1, open_)
	var ways: Array = run.ways()
	for l in run.map.size():
		for i in run.map[l].size():
			var d: Dictionary = run.map[l][i]
			var p := where(l, i)
			var can: bool = l == run.layer + 1 and i in ways
			var past: bool = l < run.layer or l == run.layer
			var say := _about(d)
			var hot := spot(Rect2(p - Vector2(20, 20), Vector2(40, 40)), "n%d%d" % [l, i], _go.bind(i) if can else Callable(), say, can)
			if can:
				var r := 22.0 + (sin(t * 5.0) * 1.5 if not hot else 2.0)
				on.draw_arc(p, r, 0, TAU, 28, Color("c93a22"), 2.0)
				on.draw_circle(p, r - 1, Color(0.55, 0.08, 0.06, 0.28))
			else:
				on.draw_circle(p, 20, Color(0.2, 0.1, 0.1, 0.18))
			Pic.put(on, "nodes", d["kind"], p, Color.WHITE if can or (l == run.layer and i == run.spot) else (Color(0.5, 0.42, 0.42) if past else Color(0.82, 0.76, 0.74)))
			if not past:
				var n: String = E.T[d["key"]]["name"].trim_prefix("THE ") if d["key"] != "" else {"event": "???", "rest": "BED", "butcher": "BUTCHER"}[d["kind"]]
				var y := 19.0
				for line in Pic.lines(n.capitalize(), 70, 8, true):
					_ink(on, line, p + Vector2(0, y), 8, 1)
					y += 9
			if past and _been(l, i):
				for k in range(-11, 12):
					on.draw_rect(Rect2(p + Vector2(k, k), Vector2(3, 2)), Color("8f1a14"))
					on.draw_rect(Rect2(p + Vector2(k, -k), Vector2(3, 2)), Color("8f1a14"))
	# a freckle that isn't a freckle
	if run.secret >= 0 and run.layer >= 0:
		var p := Vector2(80 + (run.secret * 37) % 470, 92 if run.secret % 2 == 0 else 250)
		on.draw_rect(Rect2(p, Vector2(3, 2)), INK_)
		on.draw_rect(Rect2(p + Vector2(1, -1), Vector2(1, 4)), INK_)
		if spot(Rect2(p - Vector2(5, 5), Vector2(13, 13)), "secret", _secret, "", false):
			on.draw_arc(p + Vector2(1, 1), 6, 0, TAU, 12, Color("8f1a14"), 1.0)
			tip = "That's not on the map."
	if tip == "":
		tip = "Choose where to go." if going < 0 else ""
	on.draw_rect(Rect2(64, 282, 512, 28), Color(0.06, 0.03, 0.03, 0.88))
	on.draw_rect(Rect2(64, 282, 512, 1), INK_)
	# you, and two buttons
	on.draw_rect(Rect2(64, 312, 512, 1), INK_)
	Pic.icon(on, "heart", Vector2(72, 264), Color("8f1a14"), false)
	_ink(on, "%d/%d" % [run.hp, run.hp_max], Vector2(85, 262), 16 if run.hp < 100 else 8, 0)
	button(on, Rect2(404, 260, 82, 16), "YOUR RING", _look, "Look at your ring and change it. Or press R.")
	button(on, Rect2(494, 260, 74, 16), "MENU", g.pause, "Or press ESC.")
	var keys: Array = run.charms.keys()
	for i in keys.size():
		var c := Vector2(184 + i * (25.0 if keys.size() < 9 else 205.0 / keys.size()), 268)
		Pic.put(on, "charms", keys[i], c)
		if g.pointing(Rect2(c - Vector2(12, 12), Vector2(24, 24))):
			tip = C.T[keys[i]][0].to_upper() + ": " + C.T[keys[i]][1]
	if going >= 0:
		on.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, clampf(going_t * 2.4, 0, 1)))


func _been(l: int, i: int) -> bool:
	return g.run.map[l][i].get("been", false) or (l == g.run.layer and i == g.run.spot)


func _about(d: Dictionary) -> String:
	if d["key"] != "":
		var e: Dictionary = E.T[d["key"]]
		var s: String = e["name"]
		if d["crown"] >= 0:
			return "CROWNED FIGHT: " + s + ". More health, and " + E.CROWN_TRICKS[d["crown"]] + ". But it gives you a charm."
		elif d["kind"] == "boss":
			return "BOSS FIGHT: " + s + ". " + e["text"]
		return "FIGHT: " + s + ". " + e["text"]
	return ABOUT[d["kind"]][0] + ". " + ABOUT[d["kind"]][1]


func _ink(on: CanvasItem, text: String, at: Vector2, size := 8, align := 0) -> void:
	Pic.say(on, text, at + Vector2(0, 1), Color(0.95, 0.75, 0.6, 0.35), size, align, true, false)
	Pic.say(on, text, at, INK_, size, align, true, false)


func _dots(on: CanvasItem, a: Vector2, b: Vector2, col: Color, size: int, walk: bool) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var far := a.distance_to(b)
	var x := 24.0 + (fposmod(t * 14.0, 7.0) if walk else 0.0)
	while x < far - 23.0:
		var p := a + d * x + n * sin(x / far * PI) * 7.0
		on.draw_rect(Rect2(p.floor(), Vector2(size + 1, size)), col)
		x += 7.0


func _go(i: int) -> void:
	if going >= 0:
		return
	going = i
	g.play("door")


func _secret() -> void:
	if g.run.go_secret():
		g.play("scream")
		g.go_on()


func _look() -> void:
	g.open_over("ring", true)


func tick(dt: float) -> void:
	super(dt)
	if going >= 0:
		going_t += dt * (4.0 if g.test_mode else 1.0)
		if going_t > 0.45:
			var i := going
			going = -1
			if g.run.layer >= 0:
				g.run.node()["been"] = true
			g.run.go(i)
			g.go_on()


func key(k: int) -> bool:
	if k == KEY_R:
		_look()
		return true
	var ways: Array = g.run.ways()
	if k >= KEY_1 and k <= KEY_4 and k - KEY_1 < ways.size():
		_go(ways[k - KEY_1])
		return true
	return false
