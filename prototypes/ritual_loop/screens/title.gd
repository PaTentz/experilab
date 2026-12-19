extends "res://prototypes/ritual_loop/view/screen.gd"
## The cover. Leave it alone and it starts playing with itself.

const Gore = preload("res://prototypes/ritual_loop/view/fx.gd")
var fire
var idle := 0.0
var last_mouse := Vector2.ZERO


func open() -> void:
	g.music("title")
	g.run = null
	fire = Gore.fire_for("ritual_loop")


func tick(dt: float) -> void:
	super(dt)
	fire.tick(dt)
	idle = idle + dt if g.mouse == last_mouse else 0.0
	last_mouse = g.mouse
	if idle > 40.0 and g.over == null and not g.test_mode and not g.demo:
		g.start_demo()


func draw(on: CanvasItem) -> void:
	on.draw_texture(Pic.tex("title"), Vector2(0, 0), Color.WHITE if int(t * 8.0) % 6 > 0 else Color(0.93, 0.92, 0.92))
	var a: Array = Pic.sheet("words")["at"]["ritual_loop"]
	var at := Vector2(320 - a[2] * 0.5, 40).floor()
	on.draw_texture_rect(fire.tex, Rect2(at - Vector2(0, 40), Vector2(fire.w, fire.h) * 2), false)
	on.draw_texture_rect_region(Pic.tex("words"), Rect2(at, Vector2(a[2], a[3])), Rect2(a[0], a[1], a[2], a[3]), Color(1.2, 1.12, 1.05))
	var list := []
	if g.has_night():
		list.append(["CONTINUE", _continue])
	list.append_array([["NEW NIGHT", _new], ["MANUAL", func(): g.open_over("manual")], ["HIGH SCORES", func(): g.open_over("scores")], ["SETTINGS", func(): g.open_over("settings")], ["WALK AWAY" if g.guest else "QUIT", g.quit_game]])
	for i in list.size():
		var r := Rect2(24, 352 - (list.size() - i) * 22, 150, 20)
		var hot := spot(r, list[i][0], list[i][1])
		if pick == "" and i == 0:
			pick = list[i][0]
		if hot:
			Pic.put(on, "props", "skull", r.position + Vector2(8, 10))
		Pic.say(on, list[i][0], r.position + Vector2(26, 2), Pic.WHITE if hot else Color("dca42c"), 16, 0, true)
	Pic.say(on, "You tried to summon a god.", Vector2(624, 314), Pic.WHITE, 8, 2, true)
	Pic.say(on, "A monster came instead.", Vector2(624, 327), Pic.WHITE, 8, 2, true)
	var line := "Nights played: %d   Survived: %d" % [g.me["nights"], g.me["wins"]] if g.me["nights"] > 0 else "Survive the night."
	Pic.say(on, line, Vector2(624, 343), Pic.GOLD, 8, 2, true)


func _continue() -> void:
	if not g.load_night():
		g.note("That night is gone.")


func _new() -> void:
	if g.me["nights"] == 0:
		g.new_night(0, 0)
	else:
		g.show_screen("setup")


func key(k: int) -> bool:
	idle = 0.0
	if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		g.by_keys = true
		enter()
		return true
	return false
