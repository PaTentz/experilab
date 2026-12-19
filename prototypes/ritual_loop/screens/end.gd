extends "res://prototypes/ritual_loop/view/screen.gd"
## How it ended. Dead: what killed you, and the step that cost most. Alive: the sun comes up, sort of.

const T = preload("res://prototypes/ritual_loop/view/table.gd")
const Gore = preload("res://prototypes/ritual_loop/view/fx.gd")

const DAWN := [
	"It comes up the stairs with you. It sits down at your kitchen table. It asks for coffee.\n\nIt isn't a god. But it's polite, and it isn't angry any more.",
	"The circle goes cold. Upstairs it's morning. Every clock in the house is right, for once.\n\nOn the cellar floor, in your handwriting: SAME TIME TOMORROW.",
	"A god did come, in the end. It looked at the dead monsters. It looked at you.\n\n\"You didn't need me,\" it said.",
]

var won := false
var name_ := ""
var asking := false              # a new high score: your name, please
var score := 0
var kept := false
var place := -1
var worst := {}
var fire


func _init(main = null) -> void:
	super(main)
	if g == null:
		return
	won = g.run.state == "won"
	score = g.run.score()
	fire = Gore.fire_for("dawn" if won else "dead")
	for l: Dictionary in g.run.lap_log:
		var cost: int = l["was"] - l["hp"]
		if cost > 0 and (worst.is_empty() or cost > worst["cost"]):
			worst = {"cost": cost, "l": l}
	if not g.run.cheated:
		asking = g.me["scores"].size() < 10 or score > int(g.me["scores"][-1]["score"])
		name_ = g.me["name"]
	else:
		kept = true


func open() -> void:
	g.music("dawn" if won else "dead")


func tick(dt: float) -> void:
	super(dt)
	fire.strong = 1.0
	fire.tick(dt)


func draw(on: CanvasItem) -> void:
	if won:
		on.draw_texture(Pic.tex("room%d" % g.run.place()), Vector2.ZERO, Color(0.55, 0.5, 0.45))
	else:
		on.draw_texture(Pic.tex("room%d" % g.run.place()), Vector2.ZERO, Color(0.34, 0.16, 0.16))
	on.draw_rect(Rect2(0, 294, 640, 66), Pic.BLACK)
	var a: Array = Pic.sheet("words")["at"]["dawn" if won else "dead"]
	var at := Vector2(170 - a[2] * 0.5, 34).floor()
	on.draw_texture_rect(fire.tex, Rect2(at - Vector2(0, 60), Vector2(fire.w, fire.h) * 3), false, Color.WHITE if not won else Color(1.0, 1.0, 0.8))
	on.draw_texture_rect_region(Pic.tex("words"), Rect2(at, Vector2(a[2], a[3])), Rect2(a[0], a[1], a[2], a[3]), Color(1.15, 1.1, 1.05))
	if won:
		Pic.para(on, DAWN[(g.run.seed_ + g.run.ring_i) % DAWN.size()], Vector2(24, 122), 296, Pic.WHITE, 8, 0, false, 4)
	else:
		_autopsy(on)
	_numbers(on)
	var y := 306
	if asking and not kept:
		Pic.say(on, "YOUR NAME:", Vector2(196, y + 8), Pic.GOLD, 16, 0, true)
		var w := Pic.width("YOUR NAME: ", 16, true)
		Pic.say(on, name_ + ("_" if int(t * 3.0) % 2 == 0 and name_.length() < 8 else ""), Vector2(196 + w, y + 8), Pic.WHITE, 16, 0, true)
		button(on, Rect2(460, y + 4, 90, 24), "KEEP", _keep, "", name_ == "", 16)
		Pic.say(on, "Type it, then press ENTER.", Vector2(320, y + 36), Pic.GREY.lightened(0.3), 8, 1)
		return
	if g.run.cheated:
		Pic.say(on, "You cheated. Good for you. This one doesn't count.", Vector2(320, y - 4), Pic.GREY.lightened(0.3), 8, 1)
	var b := [["AGAIN", _again, "A new night with the same ring, right now. ENTER."], ["OTHER RING", _other, "Choose another ring, or make it harder."], ["TITLE", _title, ""]]
	if won:
		b.push_front(["KEEP GOING", _deeper, "Go on with this ring, level after level, for as long as you last. Your score keeps growing."])
	for i in b.size():
		button(on, Rect2(320 - b.size() * 77 + i * 154, y + 10, 153, 24), b[i][0], b[i][1], b[i][2], false, 16)


func _autopsy(on: CanvasItem) -> void:
	var f = g.run.fight
	if f == null:
		return
	Pic.put(on, f.key, "idle0_%d" % (int(t * 4.0) % 4), Vector2(176, 198), Color(0.7, 0.6, 0.6))
	var n: String = E.T[f.key]["name"]
	Pic.say(on, n, Vector2(170, 112), Pic.PALE, 8, 1, true)
	if worst.is_empty():
		return
	var l: Dictionary = worst["l"]
	var why := ""
	for e: Array in l["what"]:
		match e[0]:
			"curse": why = "a curse hit you"
			"fined": why = "you paid for using a rune twice"
			"misfire": why = "your slot was rusty, and it hit you"
			"silent": why = "your rune was silent, and it hit you"
	if why == "":
		why = "it hit you"
	Pic.panel(on, Rect2(22, 252, 300, 32))
	Pic.say(on, "YOUR WORST STEP WAS NUMBER %d" % l["step"], Vector2(172, 257), Pic.GOLD, 8, 1, true)
	Pic.say(on, "-%d blood: %s." % [worst["cost"], why], Vector2(172, 270), Color("ff9070"), 8, 1)


func _numbers(on: CanvasItem) -> void:
	var r = g.run
	var s: Dictionary = r.stats
	Pic.panel(on, Rect2(344, 14, 280, 270))
	Pic.say(on, "SCORE", Vector2(356, 24), Pic.GOLD, 8, 0, true)
	Pic.say(on, str(int(score * clampf(t * 1.2, 0, 1))), Vector2(612, 20), Pic.WHITE, 24, 2, true)
	var sec := int(s["seconds"])
	var rows := [["Got to", "level %d of 3" % r.circle if r.circle <= 3 else "level %d" % r.circle], ["Fights won", str(s["fights"] - (0 if won else 1))], ["Steps", str(s["steps"])], ["Rites", str(s["rites"])],
		["Biggest hit", str(s["biggest"])], ["Blood lost", str(s["hurt"])], ["Curses that hit you", str(s["curses"])], ["Time", "%d:%02d" % [sec / 60, sec % 60]],
		["Ring", N.RINGS[r.ring_i]["name"].capitalize()], ["Omen", N.OMENS[r.omen]["name"].capitalize()], ["Difficulty", "%d. %s" % [r.depth, N.DEPTHS[r.depth]["name"].capitalize()]], ["Night", "no. %d" % r.seed_]]
	for i in rows.size():
		var y := 50 + i * 13
		Pic.say(on, rows[i][0], Vector2(356, y), Pic.GREY.lightened(0.35))
		Pic.say(on, rows[i][1], Vector2(612, y), Pic.PALE, 8, 2, true)
	Pic.say(on, "The ring you won with." if won else "You may meet this ring again.", Vector2(484, 212), Pic.GREY.lightened(0.3), 8, 1)
	for i in r.ring.size():
		var p := Vector2(484 + (i - (r.ring.size() - 1) * 0.5) * minf(38.0, 264.0 / r.ring.size()), 246).round()
		Pic.rune(on, r.ring[i], p)
		if g.pointing(Rect2(p - Vector2(17, 17), Vector2(34, 34))):
			tip = rune_line(r.ring[i])


func line_at() -> Rect2:
	return Rect2(20, 344, 600, 14)


func typed(c: String) -> bool:
	if not asking or kept:
		return false
	if c == " " and name_ == "":
		return true
	if name_.length() < 8:
		name_ += c.to_upper()
		g.play("type")
	return true


func _keep() -> void:
	if name_.strip_edges() == "":
		return
	kept = true
	g.me["name"] = name_
	g.me["scores"].append({"name": name_, "score": score, "ring": g.run.ring_i, "depth": g.run.depth, "circle": g.run.circle, "won": won, "omen": g.run.omen, "seed": g.run.seed_})
	g.me["scores"].sort_custom(func(a, b): return a["score"] > b["score"])
	g.me["scores"] = g.me["scores"].slice(0, 10)
	g.save_me()
	g.play("rite1")


func _again() -> void:
	g.new_night(g.run.ring_i, g.run.depth)


func _other() -> void:
	g.run = null
	g.show_screen("setup")


func _title() -> void:
	g.run = null
	g.show_screen("title")


func _deeper() -> void:
	if g.run.go_deeper():
		g.go_on()


func key(k: int) -> bool:
	if asking and not kept:
		match k:
			KEY_ENTER, KEY_KP_ENTER: _keep()
			KEY_BACKSPACE: name_ = name_.left(-1)
		return true
	if k in [KEY_ENTER, KEY_KP_ENTER] and not g.by_keys and t > 0.6:
		_again()
		return true
	if k == KEY_ESCAPE:
		_title()
		return true
	return false
