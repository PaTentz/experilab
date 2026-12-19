extends "res://prototypes/ritual_loop/view/screen.gd"
## The booklet that came in the box. How to play, every rune, and what you've met down there so far.

const HOW := [
	["HOW TO PLAY", "You have a ring of runes. A flame goes round it, one rune at a time. A creature stands in the middle. Kill it before it kills you.\n\nEVERY STEP:\n1. If you like, swap ONE rune: one from your hand takes the place of one in your ring.\n2. Press SPACE. The rune the flame is on goes off.\n3. The creature makes its move. You always see its next 3.\n4. Half of your shield fades. The flame moves on.\n\nThe rune the flame is on is LOCKED. It's too late to swap that one, so think one step ahead.\n\nNothing is random after you press SPACE. Before that, Z takes your swap back."],
	["RITES", "When the flame has been all the way round, that's one LAP. Then your whole ring is judged, and the best pattern in it goes off:\n\nTRINITY: 3 of one family side by side. Each family has its own.\nBRAID: only two families, taking turns.\nGATHERING: five families or more.\nDEVOTION: only one family. Nothing hits harder.\n\nA slot with rust, a curse, an egg or ash has no family, so it can spoil your pattern.\n\nMost fights are won by rites. That's why creatures attack your ring."],
	["WHAT IT DOES TO YOU", "The signs beside your runes are its next moves. Each happens when the flame is on that rune.\nRED hurts you. PURPLE hurts your ring. BLUE protects the creature.\n\nRUST: nothing happens in that slot, once.\nNAIL: you can't swap that slot for a lap.\nCURSE: costs you blood when the flame gets there. Swap it into your hand: there it does nothing.\nEGG: hatches into a curse. Put any rune on it.\nEAT: the slot is gone for a lap.\nASH: a dead slot. Put any rune on it.\n\nAfter the fight you get all your runes back."],
	["KEYS", "SPACE: one step. Hold it to keep going.\nMOUSE: drag a rune from your hand onto a slot. Or click the rune, then the slot.\nNO MOUSE: 1 to 5 picks a rune, the arrows pick a slot, ENTER swaps.\nZ: take your swap back.\nR: change your ring (on the map).\nESC: menu.\nF10: another screen (old monitor, arcade).\nF11: full screen.\n\nPoint at anything to read what it is.\n\nThere are words you can type while you play. Most of them start with \"rit\". They're cheating."],
]
var page := 0
var pages := []          # ["how", i] ["runes", family] ["beasts", i] ["charms", i] ["nights", i]
var at := -1             # the rune being looked at


func _init(main = null) -> void:
	super(main)
	covers = true
	for i in HOW.size():
		pages.append(["how", i])
	for f in 6:
		pages.append(["runes", f])
	var all := _beasts()
	for i in (all.size() + 1) / 2:
		pages.append(["beasts", i])
	for i in 3:
		pages.append(["charms", i])
	pages.append(["omens", 0])


func _beasts() -> Array:
	return ["wrongnumber"] + E.CIRCLE[1] + E.BOSSES[1] + E.CIRCLE[2] + E.BOSSES[2] + E.CIRCLE[3] + E.BOSSES[3]


func draw(on: CanvasItem) -> void:
	on.draw_rect(Rect2(0, 0, 640, 360), Color("1a1012"))
	# two pages of yellow paper
	for x in [16, 322]:
		on.draw_rect(Rect2(x, 12, 302, 312), Color("bf9f7e"))
		on.draw_rect(Rect2(x, 12, 302, 1), Color("e2caa4"))
		on.draw_rect(Rect2(x + (294 if x == 16 else 0), 12, 8, 312), Color("917058"))
		for i in 40:
			on.draw_rect(Rect2(x + (i * 73) % 296, 14 + (i * 131) % 306, 2, 1), Color("a8875f"))
	var p: Array = pages[page]
	match p[0]:
		"how":
			_ink(on, HOW[p[1]][0], Vector2(30, 24), 16, true)
			_col(on, HOW[p[1]][1], Vector2(30, 50), 272)
			_side(on, p[1])
		"runes": _runes(on, p[1])
		"beasts": _two(on, p[1])
		"charms": _charms(on, p[1])
		"omens": _omens(on)
	button(on, Rect2(16, 332, 90, 20), "< BACK", _turn.bind(-1), "", page == 0, 8)
	button(on, Rect2(534, 332, 90, 20), "NEXT >", _turn.bind(1), "", page == pages.size() - 1, 8)
	button(on, Rect2(270, 332, 100, 20), "CLOSE", g.close_over, "", false, 16)
	Pic.say(on, "%d / %d" % [page + 1, pages.size()], Vector2(190, 338), Pic.GREY.lightened(0.2), 8, 1)
	tip = ""


func _ink(on: CanvasItem, s: String, pos: Vector2, size := 8, fat := false, align := 0, col := Color("2c120c")) -> void:
	Pic.say(on, s, pos, col, size, align, fat, false)


func _col(on: CanvasItem, s: String, pos: Vector2, w: int, gap := 4, col := Color("2c120c")) -> int:
	var y := 0
	for l in Pic.lines(s, w):
		var c := l.find(":")
		if c > 0 and l.left(c) == l.left(c).to_upper() and c < 16 and l.left(1) >= "A":
			_ink(on, l.left(c + 1), pos + Vector2(0, y), 8, true, 0, Color("8f1a14"))
			_ink(on, l.substr(c + 1), pos + Vector2(Pic.width(l.left(c + 1), 8, true), y), 8, false, 0, col)
		else:
			_ink(on, l, pos + Vector2(0, y), 8, false, 0, col)
		y += 8 + gap
	return y


func _side(on: CanvasItem, i: int) -> void:
	match i:
		0:
			little(on, 0, [1, 9, 1, 9, 17], Vector2(472, 106), 0.62)
			Pic.rune(on, 1, Vector2(472, 43))
			_ink(on, "LOCKED", Vector2(472, 70), 8, true, 1)
			_ink(on, "the flame goes round", Vector2(472, 106), 8, false, 1)
			_col(on, "The numbers on a rune are what it will do:\nWHITE: damage.   ORANGE: burn.\nBLUE: shield.   GREEN: healing.\n\nBURN: hurts the creature every step, 1 less each time.\nPOWER: +1 power is 1 more damage or shield.\nANGER: every 10 steps the creature hits 1 harder.", Vector2(338, 196), 272, 3)
		1:
			var y := 34
			for x: Array in [["TRINITY", [1, 2, 6]], ["BRAID", [1, 9, 1, 9]], ["GATHERING", [1, 9, 17, 25, 33]], ["DEVOTION", [41, 42, 44, 45, 41]]]:
				_ink(on, x[0], Vector2(338, y), 8, true)
				for k in x[1].size():
					Pic.rune(on, x[1][k], Vector2(358 + k * 46, y + 32))
				y += 68
		2:
			var kinds := [[E.RUST, "rust"], [E.NAIL, "nails"], [E.EGG, "glue"], [E.EAT, "bitten"]]
			for k in kinds.size():
				var c := Vector2(400 + (k % 2) * 140, 80 + (k / 2) * 110)
				if kinds[k][1] != "bitten":
					Pic.put(on, "props", "socket", c)
					Pic.rune(on, R.EGG if k == 2 else 9, c)
				Pic.put(on, "props", kinds[k][1], c)
				_ink(on, Table.MOVES[kinds[k][0]][1], c + Vector2(0, 34), 8, true, 1)
			Pic.rune(on, R.CURSE, Vector2(430, 280))
			Pic.rune(on, R.ASH, Vector2(510, 280))
			_ink(on, "CURSE", Vector2(430, 302), 8, true, 1)
			_ink(on, "ASH", Vector2(510, 302), 8, true, 1)
		3:
			_ink(on, "FAMILIES", Vector2(338, 34), 16, true)
			var say := ["damage.", "shield. It keeps you alive.", "damage that goes on and on.", "sets off your other runes.", "gets better the longer you leave it.", "strong, but it takes or gives blood."]
			for k in 6:
				Pic.rune(on, 1 + k * 8, Vector2(360, 80 + k * 40))
				_ink(on, R.FAMILIES[k], Vector2(390, 70 + k * 40), 8, true)
				_ink(on, say[k], Vector2(390, 82 + k * 40))


func _runes(on: CanvasItem, f: int) -> void:
	_ink(on, R.FAMILIES[f], Vector2(30, 24), 24, true, 0, Color("8f1a14"))
	_ink(on, "CARVED", Vector2(338, 30), 16, true)
	for k in 8:
		var r: int = f * 8 + k + 1
		var y := 72 + k * 32
		var met: bool = r in g.me["seen_runes"] or r in R.STARTERS
		if met:
			Pic.rune(on, r, Vector2(46, y))
			_ink(on, R.title(r), Vector2(72, y - 13), 8, true)
			_col(on, R.text(r), Vector2(72, y - 2), 226, 1)
			Pic.rune(on, r | R.CARVED, Vector2(352, y))
			_col(on, R.text(r | R.CARVED), Vector2(378, y - 8), 232, 1)
		else:
			Pic.rune(on, R.ASH, Vector2(46, y), Color(0.8, 0.75, 0.7))
			_ink(on, "?", Vector2(46, y - 8), 16, true, 1)
			_ink(on, "You haven't found this one yet.", Vector2(72, y - 4), 8, false, 0, Color("917058").darkened(0.2))


func _two(on: CanvasItem, i: int) -> void:
	var all := _beasts()
	for k in 2:
		if i * 2 + k >= all.size():
			return
		var key_: String = all[i * 2 + k]
		var x := 16 + k * 306
		var d: Dictionary = E.T[key_]
		if key_ in g.me["seen_beasts"]:
			on.draw_rect(Rect2(x + 20, 50, 262, 196), Color("1a1012"))
			Pic.put(on, key_, "idle0_%d" % (int(t * 5.0) % 4), Vector2(x + 151, 148))
			var big := Pic.width(d["name"], 16, true) < 290
			_ink(on, d["name"], Vector2(x + 151, 26 if big else 32), 16 if big else 8, true, 1, Color("8f1a14"))
			_col(on, d["text"], Vector2(x + 24, 254), 256, 2)
			_ink(on, "Health %d%s" % [d["hp"], ". BOSS." if d.get("boss", false) else ""], Vector2(x + 24, 280), 8, true)
			var kinds := {}
			for m: Array in d["deck"]:
				kinds[m[0]] = true
			var n := 0
			for m: int in kinds:
				Pic.icon(on, Table.MOVES[m][0], Vector2(x + 24 + n * 18, 298), Color("8f1a14"), false)
				n += 1
		else:
			_ink(on, "?", Vector2(x + 151, 120), 48, true, 1, Color("917058"))
			_ink(on, "You haven't met this one yet.", Vector2(x + 151, 200), 8, false, 1)


func _charms(on: CanvasItem, i: int) -> void:
	if i == 0:
		_ink(on, "CHARMS", Vector2(30, 24), 16, true)
	var keys: Array = C.T.keys()
	for k in 10:
		var c := Vector2(44 + (k / 5) * 306, 72 + (k % 5) * 50)
		var key_: String = keys[i * 10 + k]
		Pic.put(on, "charms", key_, c)
		_ink(on, C.T[key_][0], c + Vector2(22, -14), 8, true)
		_col(on, C.T[key_][1], c + Vector2(22, -3), 232, 1)


func _omens(on: CanvasItem) -> void:
	_ink(on, "OMENS", Vector2(30, 24), 16, true)
	_ink(on, "One per night. It changes a rule.", Vector2(338, 30))
	var keys: Array = N.OMENS.keys()
	for k in keys.size():
		var c := Vector2(30 + (k / 5) * 308, 56 + (k % 5) * 50)
		var met: bool = keys[k] in g.me["omens"]
		_ink(on, N.OMENS[keys[k]]["name"] if met else "? ? ?", c, 8, true)
		_col(on, N.OMENS[keys[k]]["text"] if met else "You haven't had this one yet.", c + Vector2(0, 13), 270, 1)


func _turn(d: int) -> void:
	page = clampi(page + d, 0, pages.size() - 1)
	g.play("page")


func line_at() -> Rect2:
	return Rect2(20, 350, 600, 8)


func key(k: int) -> bool:
	match k:
		KEY_LEFT, KEY_PAGEUP:
			_turn(-1)
			return true
		KEY_RIGHT, KEY_PAGEDOWN, KEY_SPACE:
			_turn(1)
			return true
	return false
