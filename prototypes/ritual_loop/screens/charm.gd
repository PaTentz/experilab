extends "res://prototypes/ritual_loop/view/screen.gd"
## Choose a charm: a rule that bends for the rest of the night.


func open() -> void:
	g.music("calm")


func draw(on: CanvasItem) -> void:
	room(on, 0.4)
	var run = g.run
	Pic.say(on, "TAKE ONE", Vector2(320, 22), Pic.GOLD, 24, 1, true)
	Pic.say(on, "A charm changes one rule until the night ends.", Vector2(320, 52), Pic.PALE, 8, 1)
	var n: int = run.charm_offers.size()
	for i in n:
		var key_: String = run.charm_offers[i]
		var r := Rect2(320 + (i - (n - 1) * 0.5) * 176 - 80, 74, 160, 168)
		var hot := spot(r, "c%d" % i, _take.bind(i), "")
		Pic.panel(on, r, Color("33201a") if hot else Color("1c1416"), Pic.GOLD if hot else Color("917058"))
		var a: Array = Pic.sheet("charms")["at"][key_]
		var size := Vector2(a[2], a[3]) * 2
		on.draw_texture_rect_region(Pic.tex("charms"), Rect2((r.position + Vector2(80, 42 - (3 if hot else 0)) - size * 0.5).floor(), size), Rect2(a[0], a[1], a[2], a[3]))
		Pic.say(on, C.T[key_][0], r.position + Vector2(80, 80), Pic.WHITE if hot else Pic.GOLD.lightened(0.2), 8, 1, true)
		Pic.para(on, C.T[key_][1], r.position + Vector2(10, 98), 140, Pic.PALE, 8, 1, false, 3)
		if key_ in C.BARGAINS:
			Pic.say(on, "HAS A PRICE", r.position + Vector2(80, 154), Color("ef5a3a"), 8, 1, true)
	button(on, Rect2(270, 260, 100, 18), "TAKE NOTHING", _take.bind(-1), "Leave them all. Nobody will know.")
	calm_bar(on)


func _take(i: int) -> void:
	if g.run.take_charm(i):
		g.play("rite1" if i >= 0 else "down")
		if i >= 0:
			g.flash(0.0, 0.5)
		g.go_on()
