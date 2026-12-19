extends "res://prototypes/ritual_loop/view/screen.gd"
## Something new can turn up from now on: six runes, or a whole other ring.

var list: Array = []


func _init(main = null, what := []) -> void:
	super(main)
	list = what


func open() -> void:
	g.play("rite3")


func draw(on: CanvasItem) -> void:
	room(on, 0.3)
	on.draw_rect(Rect2(0, 294, 640, 66), Pic.BLACK)
	if list.is_empty():
		return
	var x: Array = list[0]
	if x[0] == "runes":
		Pic.say(on, "SIX MORE RUNES", Vector2(320, 34), Pic.GOLD, 32, 1, true)
		Pic.say(on, "From your next night on, you can find these.", Vector2(320, 74), Pic.PALE, 8, 1)
		var rest: Array = R.T.keys().filter(func(r): return r not in R.FIRST)
		var six: Array = rest.slice((x[1] - 1) * 6, x[1] * 6)
		for i in six.size():
			var c := Vector2(120 + (i % 3) * 200, 116 + (i / 3) * 94)
			Pic.rune(on, six[i], c)
			Pic.say(on, R.title(six[i]), c + Vector2(0, 24), Pic.FAM[R.fam(six[i])], 8, 1, true)
			Pic.para(on, R.text(six[i]), c + Vector2(-90, 35), 180, Pic.PALE, 8, 1)
	else:
		var d: Dictionary = N.RINGS.filter(func(q): return q["key"] == x[1])[0]
		Pic.say(on, "A NEW RING", Vector2(320, 34), Pic.BLOOD, 16, 1, true)
		Pic.say(on, d["name"], Vector2(320, 58), Pic.GOLD, 32, 1, true)
		Pic.para(on, d["text"], Vector2(100, 98), 440, Pic.WHITE, 8, 1, true, 4)
		little(on, d["shape"], d["ring"], Vector2(320, 196), 0.52)
		Pic.say(on, "You can choose it when you start a new night.", Vector2(320, 270), Pic.PALE, 8, 1)
	if int(t * 2.0) % 2 == 0:
		Pic.say(on, "PRESS ANYTHING", Vector2(320, 314), Pic.PALE, 8, 1, true)
	spot(Rect2(0, 0, 640, 360), "on", _on)


func _on() -> void:
	list.pop_front()
	if not list.is_empty():
		g.play("rite3")
	elif g.run.state in ["won", "lost"]:
		g.show_screen("end")
	elif g.run.state in ["reward", "charm"] and g.run.node()["kind"] == "boss":
		g.show_screen("tally")
	else:
		g.go_on()


func key(k: int) -> bool:
	if k == KEY_ESCAPE:
		return false
	_on()
	return true
