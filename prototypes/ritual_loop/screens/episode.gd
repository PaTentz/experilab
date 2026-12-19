extends "res://prototypes/ritual_loop/view/screen.gd"
## The page before each circle, typed out letter by letter. Any key.

const TEXT := [
	"You found a book on how to summon a god. You read it twice. You bought good chalk.\n\nYou drew the ring on your cellar floor and said the words.\n\nSomething came.\n\nIt wasn't a god.",
	"The cellar floor broke, and you fell through.\n\nUnder it there's a chapel, and the chapel is full of black water. Somebody has kept the candles lit.\n\nYour ring came down with you. It has grown.",
	"Under the chapel there is nothing. No walls, no ceiling.\n\nThere is a door, and a sky that looks back, and the ribs of whoever tried this before you.\n\nThe god must be close now. But something else is closer.",
	"You could have gone home.\n\nYou went further down.\n\nFrom here on it only gets worse. There is no end to it, only how far you get.",
]
var shown := 0.0


func open() -> void:
	g.music("map")


func line_at() -> Rect2:
	return Rect2(20, 338, 600, 20)


func tick(dt: float) -> void:
	super(dt)
	var was := int(shown)
	shown += dt * 34.0
	if int(shown) / 3 != was / 3 and shown < _text().length():
		g.play("type")


func _text() -> String:
	return TEXT[mini(g.run.circle, 4) - 1]


func draw(on: CanvasItem) -> void:
	room(on, 0.36)
	on.draw_rect(Rect2(0, 294, 640, 66), Pic.BLACK)
	Pic.say(on, "LEVEL %d" % g.run.circle, Vector2(320, 26), Pic.BLOOD, 16, 1, true)
	Pic.say(on, g.PLACES[g.run.place() - 1] if g.run.circle <= 3 else "FURTHER DOWN", Vector2(320, 48), Pic.GOLD, 32, 1, true)
	var lines := Pic.lines(_text(), 440)
	var left := int(shown)
	var y := 104
	for l in lines:
		if left <= 0:
			break
		Pic.say(on, l.left(left), Vector2(100, y), Pic.WHITE, 8, 0, true)
		left -= l.length() + 1
		y += 14
	if g.run.circle == 1:
		var om: Dictionary = N.OMENS[g.run.omen]
		Pic.panel(on, Rect2(100, 240, 440, 40))
		Pic.say(on, "TONIGHT'S OMEN: " + om["name"], Vector2(320, 247), Pic.GOLD, 8, 1, true)
		Pic.say(on, om["text"], Vector2(320, 262), Pic.PALE, 8, 1)
	elif g.run.grew:
		Pic.say(on, "YOUR RING HAS ONE MORE SLOT, AND STRONGER RITES.", Vector2(320, 262), Pic.GOLD, 8, 1, true)
	if shown > _text().length() and int(t * 2.0) % 2 == 0:
		Pic.say(on, "PRESS ANYTHING", Vector2(320, 314), Pic.PALE, 8, 1, true)
	spot(Rect2(0, 0, 640, 360), "on", _on)


func _on() -> void:
	if shown < _text().length():
		shown = 9999.0
	else:
		g.go_on()


func key(_k: int) -> bool:
	if _k == KEY_ESCAPE:
		return false
	_on()
	return true
