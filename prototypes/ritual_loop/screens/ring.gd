extends "res://prototypes/ritual_loop/view/screen.gd"
## Your ring, between fights: take runes, lay them out any way you like, burn what you can't carry.
## Also where you choose one rune to carve, copy, trade or lose.

const T = preload("res://prototypes/ritual_loop/view/table.gd")
const Gore = preload("res://prototypes/ritual_loop/view/fx.gd")

const FOR := {
	"carve": ["CARVE A RUNE", "Choose one of your runes. It gets stronger for the rest of the night."],
	"copy": ["COPY A RUNE", "Choose one of your runes. You get another one just like it."],
	"trade": ["TRADE A RUNE", "Choose one of your runes. It turns into a random carved one."],
	"remove": ["REMOVE A RUNE", "Choose one of your runes. It's gone. If it was in your ring, one from your hand takes its place."],
}

var held: Array = []             # ["ring"/"hand"/"offer", index]
var drag := false
var from := Vector2.ZERO
var skip_click := false
var table_ = null                # a pretend fight, for the numbers and the rite
var vals: Array = []
var start := {}                  # how it was when you came in
var fx: Gore
var looking := false             # opened from the map, only to look and lay


func _init(main = null, only_look := false) -> void:
	super(main)
	looking = only_look
	covers = only_look
	fx = Gore.new()


func open() -> void:
	start = g.run.save()
	_think()
	if not looking:
		g.music("calm")
	for r: int in g.run.offers:
		g.see_rune(r)


func picking() -> bool:
	return g.run.state == "pick"


func _think() -> void:
	table_ = F.new()
	table_.start("wrongnumber", g.run.ring, [], g.run.hp, g.run.hp_max, 1, -1, g.run.charms, 1.0, g.run.shape(), g.run.mods())
	vals = []
	for s in g.run.ring.size():
		vals.append(T.worth(table_, s, false))


# ------------------------------------------------------------------ doing
func _list(w: String) -> Array:
	return g.run.ring if w == "ring" else (g.run.hand if w == "hand" else g.run.offers)


func _click(w: String, i: int) -> void:
	if picking():
		_choose(w, i)
		return
	if w == "offer":
		_take(i)
		return
	if held.is_empty():
		held = [w, i]
		g.play("pick")
	elif held == [w, i]:
		held = []
		g.play("down")
	else:
		g.run.lay(held, [w, i])
		held = []
		g.play("drop")
		_think()


func _take(i: int) -> bool:
	if g.run.takes <= 0:
		g.play("no")
		return false
	g.run.take_rune(i)
	g.play("drop")
	held = []
	_think()
	return true


func _choose(w: String, i: int) -> void:
	if not g.run.can_pick([w, i]):
		g.play("no")
		g.note("That one is already carved." if g.run.pick_for == "carve" else "You need a rune in your hand to take its place.")
		return
	g.play("carve" if g.run.pick_for == "carve" else "drop")
	g.flash(0.0, 0.5)
	g.run.pick([w, i])
	g.go_on()


func _burn() -> void:
	if held.is_empty() or held[0] != "hand":
		g.play("no")
		g.note("Click a rune in your hand first, then this.")
		return
	g.run.burn_rune(held[1])
	held = []
	g.play("ignite")
	g.jolt(2)
	_think()


func _again() -> void:
	g.run.restore(start)
	held = []
	_think()


func _done() -> void:
	if looking:
		g.close_over()
		return
	if g.run.leave():
		g.go_on()
	else:
		g.play("no")


# ------------------------------------------------------------------ drawing
func tick(dt: float) -> void:
	super(dt)
	fx.tick(dt)


func draw(on: CanvasItem) -> void:
	room(on, 0.8)
	var run = g.run
	var P: Array = T.places(run.shape(), run.ring.size())
	var rite: Array = table_.rite()
	var col: Color = Pic.FAM[rite[1]] if rite[1] >= 0 else Pic.GOLD
	var beat := 0.5 + 0.5 * sin(t * 6.0)
	T.chain(on, table_, rite[2] if rite[0] != F.RITE_NONE else [], col, beat)
	for i in run.ring.size():
		var p: Vector2 = P[i]
		if i in rite[2] and rite[0] != F.RITE_NONE:
			on.draw_circle(p, 26, Color(col, 0.14 + 0.12 * beat))
		var off: bool = picking() and not run.can_pick(["ring", i])
		T.slot(on, table_, i, p, Color(0.45, 0.42, 0.45) if off else Color.WHITE)
		if held == ["ring", i]:
			_frame(on, p, Pic.GOLD)
		T.tags(on, p, vals[i], true)
		var r := Rect2(p - Vector2(T.REACH, T.REACH), Vector2(T.REACH, T.REACH) * 2)
		if spot(r, "ring%d" % i, _click.bind("ring", i), _say(run.ring[i])) and (picking() or not held.is_empty()):
			_frame(on, p, Pic.GOLD)
	rite_panel(on, table_, rite, col, false)
	charm_row(on)
	var mid := T.MID
	if run.shape() == F.PENDULUM:
		mid = Vector2(320, 105)
	if picking():
		var f: Array = FOR[run.pick_for]
		_board(on, mid, f[0], f[1], [])
	elif looking:
		_board(on, mid, "YOUR RING", "Change it any way you like. Click two runes and they trade places.", [])
	elif run.offers.is_empty() and run.takes == 0 and run.too_many() > 0:
		_board(on, mid, "TOO MANY RUNES", "Your hand holds %d. Throw the rest away." % run.hand_max(), [])
	else:
		_board(on, mid, "TAKE %d" % run.takes if run.takes > 0 else "YOUR RING", "Click one to take it, or drag it into your ring." if run.takes > 0 else "Put your runes where you want them.", run.offers)
	var mine: bool = not held.is_empty() and held[0] == "hand" and held[1] < run.hand.size()
	calm_bar(on, held[1] if mine and not g.by_keys else -1, _hand_click)
	if mine and g.by_keys:                # no pointer to carry it: it stays where it is, with a frame
		_frame(on, T.hand_at(held[1], run.hand.size()), Pic.GOLD)
	if picking():
		for i in run.hand.size():
			if not run.can_pick(["hand", i]):
				on.draw_rect(Rect2(T.hand_at(i, run.hand.size()) - Vector2(18, 18), Vector2(36, 36)), Color(0, 0, 0, 0.6))
	else:
		_sides(on)
	fx.draw_pops(on)
	if not held.is_empty() and held[0] != "ring" and not g.by_keys:
		var l := _list(held[0])
		if held[1] < l.size():
			Pic.rune(on, l[held[1]], g.mouse + Vector2(0, -6))


func _hand_click(i: int) -> void:
	_click("hand", i)


func _say(r: int) -> String:
	var s := rune_line(r)
	if g.run.pick_for == "carve" and picking() and r < R.CARVED:
		s += "  CARVED: " + R.text(r | R.CARVED)
	return s


func _board(on: CanvasItem, mid: Vector2, title: String, text: String, runes: Array) -> void:
	var w := 230.0
	var h := 116.0 if not runes.is_empty() else 32.0 + Pic.lines(text, int(w) - 16).size() * 10.0
	var box := Rect2((mid - Vector2(w, h) * 0.5).floor(), Vector2(w, h))
	Pic.panel(on, box)
	Pic.say(on, title, box.position + Vector2(w * 0.5, 6), Pic.GOLD, 16, 1, true)
	Pic.para(on, text, box.position + Vector2(8, 26), int(w) - 16, Pic.PALE, 8, 1)
	if runes.is_empty():
		return
	var gap := minf(44.0, 216.0 / runes.size())
	for i in runes.size():
		var p := (box.position + Vector2(w * 0.5 + (i - (runes.size() - 1) * 0.5) * gap, 70)).floor()
		var r: int = runes[i]
		var can: bool = g.run.takes > 0
		var hot := spot(Rect2(p - Vector2(20, 20), Vector2(40, 52)), "offer%d" % i, _click.bind("offer", i), rune_line(r))
		Pic.rune(on, r, p - Vector2(0, 2 if hot and can else 0), Color.WHITE if can else Color(0.4, 0.36, 0.36))
		if hot and can:
			_frame(on, p, Pic.GOLD)
		Pic.say(on, R.FAMILIES[R.fam(r)].capitalize(), p + Vector2(0, 24), Pic.FAM[R.fam(r)] if can else Pic.GREY, 8, 1)
	if g.run.takes > 0:
		var left: int = g.run.takes
		Pic.say(on, "%d more to take" % left, box.position + Vector2(w * 0.5, 104), Pic.GREY.lightened(0.3), 8, 1)


func _sides(on: CanvasItem) -> void:
	var run = g.run
	var many: int = run.too_many()
	# the fire for what you can't carry
	var b := Rect2(548, 110, 74, 84)
	on.draw_texture_rect(g.flame.tex, Rect2(b.position + Vector2(4, 0), Vector2(66, 72)), false)
	var hot := spot(b, "THROW AWAY", _burn, "THROW AWAY: drag a rune from your hand into the fire. It's gone for the rest of the night.")
	Pic.button(on, Rect2(536, 178, 98, 16), "THROW AWAY", hot, run.hand.is_empty())
	var box := Rect2(532, 7, 102, 92)
	Pic.panel(on, box)
	Pic.say(on, "YOUR HAND", box.position + Vector2(5, 5), Pic.GOLD, 8, 0, true)
	Pic.say(on, "%d of %d" % [run.hand.size(), run.hand_max()], box.position + Vector2(5, 17), Color("ff9070") if many > 0 else Pic.WHITE, 16, 0, true)
	if many > 0:
		Pic.para(on, "That's %d too many. Throw some away." % many, box.position + Vector2(5, 40), 94, Color("ff9070"))
	else:
		Pic.para(on, "You bring these to the next fight, to swap in.", box.position + Vector2(5, 40), 94, Pic.PALE)
	button(on, Rect2(532, 240, 102, 16), "UNDO ALL", _again, "Put everything back the way it was when you came in.", false)
	var off := many > 0
	button(on, Rect2(532, 262, 102, 24), "DONE", _done, "First throw away %s." % plural(many, "rune") if off else ("Back to the map." if looking else ("You can still take %s. Go on anyway?" % plural(run.takes, "rune") if run.takes > 0 and not run.offers.is_empty() else "Continue.")), off, 16)


func _frame(on: CanvasItem, p: Vector2, col: Color) -> void:
	for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var c := p + d * 23
		on.draw_rect(Rect2(c - Vector2(7 if d.x > 0 else 0, 1), Vector2(7, 2)), col)
		on.draw_rect(Rect2(c - Vector2(1, 7 if d.y > 0 else 0), Vector2(2, 7)), col)


# ------------------------------------------------------------------ hands
func _under(p: Vector2) -> Array:
	var P: Array = T.places(g.run.shape(), g.run.ring.size())
	for i in P.size():
		if p.distance_to(P[i]) < T.REACH + 4:
			return ["ring", i]
	for i in g.run.hand.size():
		if Rect2(T.hand_at(i, g.run.hand.size()) - Vector2(20, 20), Vector2(40, 40)).has_point(p):
			return ["hand", i]
	for s: Array in last_spots:
		if str(s[3]).begins_with("offer") and s[0].has_point(p):
			return ["offer", int(str(s[3]).substr(5))]
	return []


func press(p: Vector2) -> void:
	if picking():
		return
	var w := _under(p)
	if not w.is_empty() and held.is_empty() and (w[0] != "offer" or g.run.takes > 0):
		held = w
		from = p
		drag = true


func release(p: Vector2) -> void:
	if not drag:
		return
	drag = false
	if p.distance_to(from) <= 8:
		held = []                      # it was only a click
		return
	skip_click = true
	var to := _under(p)
	var what := held
	held = []
	if Rect2(540, 104, 90, 94).has_point(p) and what[0] == "hand":
		held = what
		_burn()
	elif what[0] == "offer":
		if not to.is_empty() and to[0] != "offer" and _take(what[1]):
			g.run.lay(["hand", g.run.hand.size() - 1], to)
		elif p.y > 300:
			_take(what[1])
		_think()
	elif not to.is_empty() and to != what and to[0] != "offer":
		g.run.lay(what, to)
		g.play("drop")
		_think()
	else:
		g.play("down")


func click(p: Vector2) -> bool:
	if skip_click:
		skip_click = false
		return true
	return super(p)


func key(k: int) -> bool:
	if k == KEY_ENTER and not g.by_keys and not picking():
		_done()
		return true
	if k == KEY_ESCAPE and (looking or not held.is_empty()):
		if held.is_empty():
			_done()
		held = []
		return true
	if k == KEY_Z and not held.is_empty():
		held = []
		return true
	return false
