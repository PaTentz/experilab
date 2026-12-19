extends "res://prototypes/ritual_loop/view/screen.gd"
## Esc.

var sure := false


func draw(on: CanvasItem) -> void:
	Pic.panel(on, Rect2(196, 60, 248, 226))
	Pic.say(on, "PAUSED", Vector2(320, 72), Pic.GOLD, 16, 1, true)
	var list := [["CONTINUE", g.close_over], ["MANUAL", func(): g.open_over("manual")], ["SETTINGS", func(): g.open_over("settings")],
		["SAVE, WALK AWAY" if g.guest else "SAVE AND QUIT", _stop], ["REALLY GIVE UP?" if sure else "GIVE UP", _give_up]]
	for i in list.size():
		button(on, Rect2(212, 104 + i * 30, 216, 24), list[i][0], list[i][1], "", false, 16)
	Pic.say(on, "It saves after every step.", Vector2(320, 262), Pic.GREY.lightened(0.3), 8, 1)
	if g.run != null:
		Pic.say(on, "Night %d. %s." % [g.run.seed_, N.OMENS[g.run.omen]["name"].capitalize()], Vector2(320, 273), Pic.GREY.lightened(0.3), 8, 1)


func _stop() -> void:
	if g.guest:
		g.quit_game()
		return
	g.save_night()
	g.run = null
	g.show_screen("title")


func _give_up() -> void:
	if not sure:
		sure = true
		return
	g.run.state = "lost"
	g.run.stats["killer"] = "you"
	g.finish_night()
	g.show_screen("end")
