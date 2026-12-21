extends RefCounted
## Every screen of the game is one of these. It draws itself anew each frame; while it draws, it says where it can be
## clicked (spot), and that's all there is to buttons. Mouse and keys work the same everywhere.

const Pic = preload("res://prototypes/ritual_loop/view/pic.gd")
const R = preload("res://prototypes/ritual_loop/data/runes.gd")
const E = preload("res://prototypes/ritual_loop/data/enemies.gd")
const C = preload("res://prototypes/ritual_loop/data/charms.gd")
const N = preload("res://prototypes/ritual_loop/data/nights.gd")
const F = preload("res://prototypes/ritual_loop/rules/fight.gd")
const Table = preload("res://prototypes/ritual_loop/view/table.gd")

var g                          # main.gd
var spots: Array = []          # [Rect2, what to do, can the arrow keys reach it, id]
var last_spots: Array = []     # the ones drawn last frame: what a click hits
var pick := ""                 # the spot the arrow keys are on
var t := 0.0                   # seconds since it opened
var tip := ""                  # the one line of explanation
var covers := false            # opened on top of another screen, and hides it
var under = null               # the one it was opened on top of


func _init(main = null) -> void:
	g = main


func open() -> void:
	pass


func tick(dt: float) -> void:
	t += dt


func draw(_on: CanvasItem) -> void:
	pass


## A key nobody else wanted. True: used.
func key(_k: int) -> bool:
	return false


func press(_p: Vector2) -> void:
	pass


func release(_p: Vector2) -> void:
	pass


# ------------------------------------------------------------------ spots
func begin() -> void:
	last_spots = spots
	spots = []
	tip = ""


## Says: this place can be clicked. True while it's pointed at.
func spot(r: Rect2, id: String, do: Callable, say := "", keys := true) -> bool:
	while spots.any(func(x): return x[3] == id):          # two buttons with the same words are still two buttons
		id += "'"
	spots.append([r, do, keys, id])
	var hot: bool = (pick == id) if g.by_keys else r.has_point(g.mouse)
	if hot and say != "":
		tip = say
	return hot


func button(on: CanvasItem, r: Rect2, text: String, do: Callable, say := "", off := false, size := 8) -> bool:
	var hot := spot(r, text, Callable() if off else do, say)
	Pic.button(on, r, text, hot and not off, off, size)
	return hot


func click(p: Vector2) -> bool:
	for i in range(last_spots.size() - 1, -1, -1):       # the last one drawn is on top
		var s: Array = last_spots[i]
		if s[0].has_point(p):
			if s[1].is_valid():
				g.play("click")
				s[1].call()
				return true
			return false
	return false


func enter() -> bool:
	for s: Array in last_spots:
		if s[3] == pick and s[1].is_valid():
			g.play("click")
			s[1].call()
			return true
	return false


## Arrow keys: to the nearest spot that way.
func walk(d: Vector2) -> void:
	var from := Vector2(320, 0)
	var found := false
	for s: Array in last_spots:
		if s[3] == pick:
			from = s[0].get_center()
			found = true
	var best := INF
	var to := ""
	for s: Array in last_spots:
		if not s[2] or s[3] == pick:
			continue
		var v: Vector2 = s[0].get_center() - from
		var along := v.dot(d)
		var cost := along + absf(v.dot(Vector2(d.y, d.x))) * 2.2
		if (along > 2.0 or not found) and cost < best:
			best = cost
			to = s[3]
	if to != "":
		pick = to
		g.play("tick")


# ------------------------------------------------------------------ pieces many screens use
## The room you're in, flickering a little.
func room(on: CanvasItem, dark := 1.0) -> void:
	var k := dark * (0.97 if int(g.time * 9.0) % 5 == 0 else 1.0)
	var at := Vector2(0, 0)
	on.draw_texture(Pic.tex("room%d" % (g.run.place() if g.run != null else 1)), at, Color(k, k, k))


func plural(n: int, one: String) -> String:
	return "%d %s%s" % [n, one, "" if n == 1 else "s"]


static func rune_line(r: int) -> String:
	var f := R.fam(r)
	return R.title(r).to_upper() + (" (%s): " % R.FAMILIES[f].capitalize() if f >= 0 else ": ") + R.text(r)


## The rite you'd get, top left.
func rite_panel(on: CanvasItem, s, rite: Array, col: Color, fighting: bool) -> void:
	var box := Rect2(6, 7, 102, 92)
	Pic.panel(on, box)
	var n: int = s.ring.size()
	var left: int = n - s.lap_steps
	Pic.say(on, "YOUR RITE" if not fighting else ("RITE NOW" if left <= 1 else "RITE IN %d" % left), box.position + Vector2(5, 5), Pic.GOLD, 8, 0, true)
	for i in n:
		var r := Rect2(box.position + Vector2(5 + i * 11, 17), Vector2(9, 4))
		on.draw_rect(r, Pic.FIRE if i < s.lap_steps else Color("3a3234"))
	if rite[0] == F.RITE_NONE:
		Pic.say(on, "NONE", box.position + Vector2(5, 27), Pic.GREY.lightened(0.15), 16, 0, true)
		Pic.para(on, "3 runes of the same colour side by side make one.", box.position + Vector2(5, 48), 94, Pic.GREY.lightened(0.3))
	else:
		Pic.say(on, F.RITE_NAMES[rite[0]], box.position + Vector2(5, 27), col, 8, 0, true)
		Pic.say(on, "of %s" % R.FAMILIES[rite[1]].capitalize() if rite[1] >= 0 else {F.BRAID: "2 taking turns", F.LITANY: "5 families", F.DEVOTION: "only 1 family"}.get(rite[0], ""),
			box.position + Vector2(5, 38), Pic.PALE)
		var o: Dictionary = s.rite_gives(rite)
		var y := 50
		for x: Array in [["hit", "hit", Color("ffc0a0"), "damage"], ["shield", "guard", Color("a8d4ff"), "shield"], ["burn", "burn", Color("ffb030"), "burn"], ["heal", "heart", Color("a8e060"), "blood"],
				["grow", "step", Color("a8e060"), "power to all"]]:
			if o[x[0]] > 0 and y < 84:
				Pic.icon(on, x[1], box.position + Vector2(5, y), x[2])
				Pic.say(on, ("+%d %s" if x[0] == "grow" else "%d %s") % [o[x[0]], x[3]], box.position + Vector2(20, y + 2), x[2])
				y += 13
		if o["echo"] and y < 84:
			Pic.say(on, "next rune twice", box.position + Vector2(5, y + 2), Color("cb8ff0"))
	if g.pointing(box):
		tip = "RITE: after one lap (as many steps as your ring has slots) your whole ring is judged. The best pattern in it goes off."


## Your charms, bottom left.
func charm_row(on: CanvasItem) -> void:
	var keys: Array = g.run.charms.keys()
	for i in keys.size():
		var row := 3
		var c := Vector2(22 + (i % row) * 32, 276 - (i / row) * 29)
		if keys.size() > 9:
			c = Vector2(18 + (i % 4) * 25, 278 - (i / 4) * 24)
		Pic.put(on, "charms", keys[i], c, Color.WHITE)
		if g.pointing(Rect2(c - Vector2(13, 13), Vector2(26, 26))):
			tip = C.T[keys[i]][0].to_upper() + ": " + C.T[keys[i]][1]


## What night this is, in the bar's right window.
func night_box(on: CanvasItem) -> void:
	var b := Rect2(445, 312, 186, 44)
	var r = g.run
	Pic.say(on, g.PLACES[r.place() - 1] if r.circle <= 3 else "LEVEL %d" % r.circle, b.position + Vector2(5, 4), Pic.WHITE, 8, 0, true)
	Pic.say(on, N.OMENS[r.omen]["name"], b.position + Vector2(5, 17), Pic.GOLD)
	Pic.say(on, N.RINGS[r.ring_i]["name"].capitalize() if r.depth == 0 else "%s, difficulty %d" % [N.RINGS[r.ring_i]["name"].trim_prefix("THE ").capitalize(), r.depth], b.position + Vector2(5, 29), Pic.GREY.lightened(0.35))
	if g.pointing(b):
		tip = N.OMENS[r.omen]["name"] + ": " + N.OMENS[r.omen]["text"]


## The bar between fights: you, your blood, your spare runes.
func calm_bar(on: CanvasItem, skip := -1, click := Callable()) -> void:
	var r = g.run
	Table.bar(on)
	Table.face(on, r.hp, r.hp_max, "", g.mouse)
	Table.jar(on, r.hp, r.hp_max, -1, g.time)
	Table.you(on, r.hp, r.hp_max, 0)
	for i in r.hand.size():
		var p := Table.hand_at(i, r.hand.size())
		var hot := spot(Rect2(p - Vector2(20, 20), Vector2(40, 40)), "hand%d" % i, click.bind(i) if click.is_valid() else Callable(), rune_line(r.hand[i]), click.is_valid())
		if i != skip:
			Pic.rune(on, r.hand[i], p - Vector2(0, 3 if hot and click.is_valid() else 0))
	if r.hand.is_empty():
		Pic.say(on, "YOUR HAND IS EMPTY", Vector2(320, 331), Pic.GREY, 8, 1)
	night_box(on)


## A ring drawn small, to show its shape: stones at a fraction of their places.
func little(on: CanvasItem, shape: int, ring: Array, c: Vector2, size: float) -> void:
	var P: Array = Table.places(shape, ring.size())
	var mid := Vector2(320, 170) if shape == F.PENDULUM else (Vector2(320, 150))
	var f = F.new()
	f.start("wrongnumber", ring, [], 60, 60, 1, -1, {}, 1.0, shape)
	for i in f.path.size():
		var a: Vector2 = c + (P[f.path[i]] - mid) * size
		var b: Vector2 = c + (P[f.path[(i + 1) % f.path.size()]] - mid) * size
		on.draw_line(a.round(), b.round(), Color("614436"), 1.0)
	for i in ring.size():
		var p: Vector2 = (c + (P[i] - mid) * size).round()
		if size > 0.5:
			Pic.rune(on, ring[i], p)
		else:
			on.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Pic.BLACK)
			on.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Pic.FAM[R.fam(ring[i])])
	var fl: Vector2 = (c + (P[f.flame] - mid) * size).round()
	on.draw_texture_rect(g.flame.tex, Rect2(fl + Vector2(-7, -16), Vector2(14, 15)), false)
	if shape == F.TWINS:
		fl = (c + (P[f.opp[f.flame]] - mid) * size).round()
		on.draw_texture_rect(g.flame.tex, Rect2(fl + Vector2(-7, -16), Vector2(14, 15)), false)
