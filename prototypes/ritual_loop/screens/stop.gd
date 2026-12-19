extends "res://prototypes/ritual_loop/view/screen.gd"
## A bed, the butcher, or something strange: a picture, what's going on, and what you can do about it.

const T = preload("res://prototypes/ritual_loop/view/table.gd")
var kind := ""
var what := ""


func open() -> void:
	kind = g.run.state
	what = g.run.event if kind == "event" else kind
	g.music("calm")
	if kind == "butcher":
		for s: Array in g.run.stock:
			if s[0] == "rune":
				g.see_rune(s[1])


func draw(on: CanvasItem) -> void:
	room(on, 0.32)
	var run = g.run
	var pic_ := Rect2(14, 14, 252, 168)
	Pic.panel(on, pic_)
	on.draw_texture_rect_region(Pic.tex("stops_" + what), pic_, Rect2(0, 0, 252, 168), Color(0.97, 0.97, 0.97) if int(t * 8.0) % 5 == 0 else Color.WHITE)
	match kind:
		"rest": _rest(on)
		"butcher": _butcher(on)
		_: _event(on)
	# your ring, so you can decide
	Pic.say(on, "YOUR RING", Vector2(14, 196), Pic.GOLD, 8, 0, true)
	for i in run.ring.size():
		var p := Vector2(34 + i * 46, 228)
		if run.ring.size() > 5:
			p.x = 32 + i * (230.0 / (run.ring.size() - 1))
		p = p.round()
		Pic.rune(on, run.ring[i], p)
		if g.pointing(Rect2(p - Vector2(18, 18), Vector2(36, 36))):
			tip = rune_line(run.ring[i])
	charm_line(on)
	calm_bar(on)


func charm_line(on: CanvasItem) -> void:
	var keys: Array = g.run.charms.keys()
	for i in keys.size():
		var c := Vector2(28 + i * minf(30.0, 238.0 / keys.size()), 270)
		Pic.put(on, "charms", keys[i], c)
		if g.pointing(Rect2(c - Vector2(13, 13), Vector2(26, 26))):
			tip = C.T[keys[i]][0].to_upper() + ": " + C.T[keys[i]][1]


func _head(on: CanvasItem, title: String, text: String) -> float:
	Pic.say(on, title, Vector2(284, 16), Pic.GOLD, 16 if Pic.width(title, 16, true) < 345 else 8, 0, true)
	return 40.0 + Pic.para(on, text, Vector2(284, 38), 340, Pic.PALE, 8, 0, false, 3)


## One thing you can do: its name, and what it does.
func _option(on: CanvasItem, r: Rect2, name_: String, does: String, do: Callable, off := false) -> float:
	r.size.y = 25 + Pic.lines(does, int(r.size.x) - 16).size() * 10
	var hot := spot(r, name_, Callable() if off else do, "")
	Pic.button(on, r, "", hot and not off, off)
	Pic.say(on, name_, r.position + Vector2(9, 7), Pic.GREY if off else (Pic.WHITE if hot else Pic.GOLD.lightened(0.2)), 8, 0, true)
	Pic.para(on, does, r.position + Vector2(9, 20), int(r.size.x) - 16, Pic.GREY if off else Pic.PALE)
	return r.size.y


func _event(on: CanvasItem) -> void:
	if not N.EVENTS.has(g.run.event):
		return
	var e: Dictionary = N.EVENTS[g.run.event]
	var y := maxf(96.0, _head(on, e["name"], e["text"]) + 10.0)
	for i in e["options"].size():
		var o: Array = e["options"][i]
		var off: bool = not g.run.can_choose(i)
		y += 9 + _option(on, Rect2(284, y, 340, 36), o[0], o[1] if not off else o[1] + " (You can't.)", _choose.bind(i), off)


func _choose(i: int) -> void:
	if g.run.choose(i):
		g.play("drop")
		g.go_on()


func _rest(on: CanvasItem) -> void:
	var y := _head(on, "A BED, OF SORTS", "Somebody counted twelve nights here. The mattress is still warm. You have time for one thing.") + 14
	var heal: int = g.run.rest_heal()
	_option(on, Rect2(284, y, 340, 36), "SLEEP", "Heal %d. (You have %d of %d.)" % [heal, g.run.hp, g.run.hp_max] if heal > 0 else "Your swollen heart keeps you awake. No healing.", _do_rest.bind(true), heal <= 0)
	_option(on, Rect2(284, y + 46, 340, 36), "CARVE A RUNE", "One of your runes gets stronger for the rest of the night.", _do_rest.bind(false))


func _do_rest(heal: bool) -> void:
	if g.run.do_rest(heal):
		g.play("heal" if heal else "pick")
		g.go_on()
	else:
		g.play("no")
		g.note("All your runes are already carved.")


func _butcher(on: CanvasItem) -> void:
	_head(on, "THE BUTCHER", "\"All fresh. You pay the usual way.\" He means blood.")
	var run = g.run
	for i in run.stock.size():
		var s: Array = run.stock[i]
		var r := Rect2(284 + (i % 3) * 116, 72 + (i / 3) * 94, 108, 86)
		var off: bool = not run.can_buy(i)
		var name_ := ""
		var say := ""
		match s[0]:
			"rune":
				name_ = R.title(s[1])
				say = rune_line(s[1])
			"charm":
				name_ = C.T[s[1]][0]
				say = "CHARM: " + C.T[s[1]][1]
			"carve":
				name_ = "Carve a rune"
				say = "Choose one of your runes. It gets stronger for the rest of the night."
			"remove":
				name_ = "Remove a rune"
				say = "Choose one of your runes to get rid of."
		if s[3]:
			on.draw_rect(r, Color(0, 0, 0, 0.5))
			Pic.say(on, "SOLD", r.get_center() - Vector2(0, 8), Pic.DARK_BLOOD.lightened(0.2), 16, 1, true)
			continue
		var hot := spot(r, "buy%d" % i, Callable() if off else _buy.bind(i), say)
		Pic.button(on, r, "", hot and not off, off)
		var c := r.position + Vector2(54, 30)
		match s[0]:
			"rune": Pic.rune(on, s[1], c)
			"charm": Pic.put(on, "charms", s[1], c)
			"carve": Pic.put(on, "nodes", "butcher", c)
			"remove": Pic.put(on, "nodes", "fight", c)
		Pic.say(on, name_, r.position + Vector2(54, 54), Pic.PALE, 8, 1)
		Pic.icon(on, "leech", r.position + Vector2(36, 68), Color("c93a22") if not off else Pic.GREY)
		Pic.say(on, str(s[2]), r.position + Vector2(51, 66), Pic.WHITE if not off else Pic.GREY, 16, 0, true)
	var many: int = run.too_many()
	button(on, Rect2(516, 262, 108, 24), "LEAVE" if many == 0 else "TOO MANY", _leave, "Back to the map." if many == 0 else "You have %s too many in your hand. Click to throw some away." % plural(many, "rune"), false, 16)


func _buy(i: int) -> void:
	if g.run.buy(i):
		g.play("chop")
		g.flash(0.35, 0.0)
		g.jolt(3)
		if g.run.state != "butcher":
			g.go_on()
		else:
			g.save_night()


func _leave() -> void:
	if g.run.too_many() > 0:
		g.open_over("burn")
	elif g.run.close_butcher():
		g.go_on()
