extends "res://prototypes/ritual_loop/view/screen.gd"
## Settings. Everything you change happens at once.

const ROWS := [
	["sound", "SOUND", "How loud the sounds are."], ["music", "MUSIC", "How loud the music is."], ["look", "SCREEN", "Clean pixels, an old monitor, or a curved arcade screen. Or press F10."],
	["speed", "SPEED", "How fast every step plays."], ["flash", "FLASHES", "Turn this off if bright flashes bother you."], ["jolt", "SHAKING", "Off: the picture never shakes."],
	["full", "FULL SCREEN", "Or press F11."],
]
const SPEEDS := ["SLOW", "NORMAL", "FAST", "VERY FAST"]
var sure := ""


func draw(on: CanvasItem) -> void:
	Pic.panel(on, Rect2(140, 34, 360, 258))
	Pic.say(on, "SETTINGS", Vector2(320, 44), Pic.GOLD, 16, 1, true)
	for i in ROWS.size():
		if ROWS[i][0] == "full" and g.guest:          # the window isn't ours
			continue
		var k: String = ROWS[i][0]
		var y := 72 + i * 22
		var v = g.me["set"][k]
		Pic.say(on, ROWS[i][1], Vector2(160, y + 5), Pic.PALE, 8, 0, true)
		if v is bool:
			button(on, Rect2(340, y, 140, 18), "ON" if v else "OFF", _flip.bind(k), ROWS[i][2])
		else:
			button(on, Rect2(340, y, 20, 18), "<", _turn.bind(k, -1), ROWS[i][2])
			button(on, Rect2(460, y, 20, 18), ">", _turn.bind(k, 1), ROWS[i][2])
			if k == "speed" or k == "look":
				Pic.say(on, SPEEDS[v] if k == "speed" else ["CLEAN", "MONITOR", "ARCADE"][v], Vector2(410, y + 5), Pic.WHITE, 8, 1, true)
			else:
				for j in 10:
					on.draw_rect(Rect2(366 + j * 9, y + 4, 7, 10), Pic.FIRE if j < v else Color("3a3234"))
	button(on, Rect2(160, 232, 150, 18), "RESET LESSONS", _lessons, "The help boxes of your first fights come back.")
	button(on, Rect2(330, 232, 150, 18), "SURE? CLICK AGAIN" if sure == "wipe" else "ERASE EVERYTHING", _wipe, "Erases your scores, rings, runes and saved night. You can't undo this.")
	button(on, Rect2(270, 262, 100, 20), "DONE", g.close_over, "", false, 16)


func _flip(k: String) -> void:
	g.me["set"][k] = not g.me["set"][k]
	g.apply_settings()


func _turn(k: String, d: int) -> void:
	g.me["set"][k] = clampi(g.me["set"][k] + d, 0, 3 if k == "speed" else (2 if k == "look" else 10))
	g.apply_settings()


func _lessons() -> void:
	g.teacher.forget_all()
	g.note("The lessons are back.")


func _wipe() -> void:
	if sure != "wipe":
		sure = "wipe"
		return
	sure = ""
	var keep: Dictionary = g.me["set"]
	g.me = g.FRESH.duplicate(true)
	g.me["set"] = keep
	g.erase_night()
	g.run = null
	g.save_me()
	g.show_screen("title")
