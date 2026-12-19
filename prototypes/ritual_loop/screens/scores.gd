extends "res://prototypes/ritual_loop/view/screen.gd"
## The ten best nights on this machine.


func _init(main = null) -> void:
	super(main)
	covers = true


func draw(on: CanvasItem) -> void:
	on.draw_texture(Pic.tex("title"), Vector2.ZERO, Color(0.32, 0.30, 0.32))
	Pic.say(on, "HIGH SCORES", Vector2(320, 14), Pic.GOLD, 32, 1, true)
	var s: Array = g.me["scores"]
	if s.is_empty():
		Pic.say(on, "Nobody yet. Somebody has to be first.", Vector2(320, 160), Pic.PALE, 8, 1)
	for i in s.size():
		var d: Dictionary = s[i]
		var y := 62 + i * 24
		var c := Pic.WHITE if i == 0 else Pic.PALE
		Pic.say(on, "%d" % (i + 1), Vector2(70, y), Pic.GREY.lightened(0.2), 16, 2, true)
		Pic.say(on, d["name"], Vector2(84, y), c, 16, 0, true)
		Pic.say(on, str(int(d["score"])), Vector2(330, y), Pic.GOLD, 16, 2, true)
		Pic.say(on, "%s, difficulty %d" % [N.RINGS[int(d["ring"])]["name"].capitalize(), int(d["depth"])], Vector2(350, y - 1), Pic.PALE)
		Pic.say(on, ("survived" if d["won"] else "died on level %d" % int(d["circle"])) + ", night %d" % int(d["seed"]), Vector2(350, y + 9), Color("a8e060") if d["won"] else Pic.GREY.lightened(0.2))
	button(on, Rect2(270, 326, 100, 22), "BACK", g.close_over, "", false, 16)


func line_at() -> Rect2:
	return Rect2(20, 312, 600, 12)
