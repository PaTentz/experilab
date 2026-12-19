extends "res://prototypes/ritual_loop/view/screen.gd"
## The numbers after a boss, counting up the way they used to.

var rows: Array = []
var shown := 0.0


func _init(main = null) -> void:
	super(main)
	if g == null:
		return
	var s: Dictionary = g.run.stats
	rows = [["FIGHTS", s["fights"]], ["STEPS", s["steps"]], ["RITES", s["rites"]], ["BIGGEST HIT", s["biggest"]], ["BLOOD LOST", s["hurt"]],
		["CURSES THAT HIT YOU", s["curses"]], ["TIME", int(s["seconds"])]]


func open() -> void:
	g.music("map")


func tick(dt: float) -> void:
	super(dt)
	var was := int(shown)
	shown += dt * 3.2
	if int(shown) != was and was < rows.size():
		g.play("hit_small")


func draw(on: CanvasItem) -> void:
	room(on, 0.36)
	on.draw_rect(Rect2(0, 294, 640, 66), Pic.BLACK)
	Pic.say(on, g.PLACES[mini(3, g.run.circle) - 1], Vector2(320, 26), Pic.GOLD, 32, 1, true)
	Pic.say(on, "SURVIVED", Vector2(320, 62), Pic.BLOOD, 32, 1, true)
	for i in rows.size():
		if i > shown:
			break
		var y := 112 + i * 20
		var n := int(rows[i][1] * clampf(shown - i, 0.0, 1.0))
		Pic.say(on, rows[i][0], Vector2(170, y + 4), Pic.PALE, 8, 0, true)
		for x in range(170 + Pic.width(rows[i][0], 8, true) + 6, 400, 6):
			on.draw_rect(Rect2(x, y + 10, 2, 1), Pic.GREY)
		Pic.say(on, "%d:%02d" % [n / 60, n % 60] if rows[i][0] == "TIME" else str(n), Vector2(470, y), Pic.WHITE, 16, 2, true)
	Pic.say(on, "You got %d blood back." % (N.BOSS_HEAL >> 1 if g.run.depth >= 11 else N.BOSS_HEAL), Vector2(320, 266), Color("a8e060"), 8, 1)
	if shown > rows.size() and int(t * 2.0) % 2 == 0:
		Pic.say(on, "PRESS ANYTHING", Vector2(320, 314), Pic.PALE, 8, 1, true)
	spot(Rect2(0, 0, 640, 360), "on", _on)


func _on() -> void:
	if shown < rows.size():
		shown = 99.0
	else:
		g.go_on()


func key(k: int) -> bool:
	if k == KEY_ESCAPE:
		return false
	_on()
	return true
