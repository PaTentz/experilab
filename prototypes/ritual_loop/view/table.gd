extends RefCounted
## The ring on the floor and the bar along the bottom: drawn the same way in a fight and between fights.

const Pic = preload("res://prototypes/ritual_loop/view/pic.gd")
const R = preload("res://prototypes/ritual_loop/data/runes.gd")
const E = preload("res://prototypes/ritual_loop/data/enemies.gd")
const F = preload("res://prototypes/ritual_loop/rules/fight.gd")

const MID := Vector2(320, 146)
const REACH := 19.0                # how far from a stone's middle you still hit it

## Every creature move: [its little picture, what it's called, what it does]. {n} is the number on the sign.
const MOVES := {
	E.HIT: ["hit", "HIT", "It hits you for {n}."],
	E.MULTI: ["many", "BITES", "It bites you {t} times, {n} each."],
	E.GUARD: ["guard", "GUARD", "It blocks the next {n} damage, until its next move."],
	E.RUST: ["rust", "RUST", "The marked slot rusts. The next time the flame gets there, nothing happens. Swapping doesn't help."],
	E.NAIL: ["nail", "NAIL", "The marked slot is nailed shut. You can't swap it for a lap."],
	E.CURSE: ["curse", "CURSE", "A curse takes the marked slot. It costs you {c} blood when the flame gets there, unless you swap it out."],
	E.STEAL: ["steal", "STEAL", "It takes the marked rune from your hand. If you like that one, put it in your ring now."],
	E.LEECH: ["leech", "DRINK", "It hits you for {n}, heals by the blood you lose, and drinks 1 more next time."],
	E.REST: ["rest", "NOTHING", "It does nothing. Enjoy it."],
	E.EGG: ["egg", "EGG", "It lays an egg in the marked slot. Put any rune on it, or it hatches into a curse."],
	E.TURN: ["turn", "REVERSE", "It turns the flame round. Your ring goes off in the other direction."],
	E.SHUFFLE: ["hooks", "HOOKS", "The runes in the two marked slots trade places."],
	E.EAT: ["eat", "EAT", "It eats the marked slot. The flame skips it until it grows back, a lap later."],
	E.COPY: ["copy", "COPY", "You take the same damage you do to it in that step ({n} at most)."],
	E.SPOIL: ["rite", "ITS RITE", "It hits you for {n}. Do 10 or more damage to it in that step and it fails."],
	E.MUTE: ["mute", "SILENCE", "The family you have most of does nothing for 2 steps."],
	E.BOTH: ["hit", "HIT AND RUST", "It hits you for {n}, and the marked slot rusts: nothing happens there once."],
}


## Red hurts you, purple hurts your ring, blue protects the creature, grey is nothing.
static func sort_of(kind: int) -> String:
	if kind == E.GUARD:
		return "blue"
	if kind == E.REST:
		return "grey"
	return "red" if kind in [E.HIT, E.MULTI, E.LEECH, E.COPY, E.SPOIL, E.BOTH] else "purple"


# ------------------------------------------------------------------ where things are
static var _places := {}


static func places(shape: int, n: int) -> Array:
	var id := shape * 100 + n
	if _places.has(id):
		return _places[id]
	var out: Array[Vector2] = []
	match shape:
		F.PENDULUM:
			for i in n:
				var a := lerpf(-1.28, 1.28, i / float(n - 1))
				out.append((Vector2(320, 106) + Vector2(sin(a) * 178.0, cos(a) * 140.0)).round())
		F.EIGHT:
			var h := n >> 1
			out.append(Vector2(320, 246))
			for side: int in [1, -1]:
				var m: int = h if side == 1 else n - 1 - h
				for k in range(1, m + 1):
					var a := deg_to_rad(146.0 - k * 292.0 / (m + 0.75))
					out.append((Vector2(320 + side * 112, 142) + Vector2(cos(a) * 66.0 * side, sin(a) * 102.0)).round())
		_:
			for i in n:
				var a := i * TAU / n
				out.append((MID + Vector2(sin(a) * 146.0, -cos(a) * 101.0)).round())
	_places[id] = out
	return out


## Which way is out, from a slot: the side its plates hang on.
static func out_of(shape: int, p: Vector2) -> Vector2:
	if shape == F.PENDULUM:
		return (p - Vector2(320, 60)).normalized()
	if shape == F.EIGHT:
		if absf(p.x - 320) < 4:
			return Vector2(0, 1)
		return ((p - Vector2(320 + signf(p.x - 320) * 112, 142)) / Vector2(66, 102)).normalized()
	return ((p - MID) / Vector2(146, 101)).normalized()


static var _links := {}


## The chain between two slots next to each other on the flame's way: [[where, which of the 8 link pictures], ...]
static func links(shape: int, n: int, a: int, b: int) -> Array:
	var id := [shape, n, mini(a, b), maxi(a, b)]
	if _links.has(id):
		return _links[id]
	var P := places(shape, n)
	var p: Vector2 = P[a]
	var q: Vector2 = P[b]
	var mid := (p + q) * 0.5
	var c := MID
	var k := 2.0 * (1.0 / cos(PI / n) - 1.0)
	if shape == F.PENDULUM:
		c = Vector2(320, 106)
		k = 0.06 + 0.5 / n
	elif shape == F.EIGHT:
		c = Vector2(320 + signf(mid.x - 320.1) * 112, 142)
		k = 0.45
	var m := mid + (mid - c) * k
	var pts: Array[Vector2] = []
	for i in 41:
		var u := i / 40.0
		pts.append(p * (1 - u) * (1 - u) + m * 2 * u * (1 - u) + q * u * u)
	var total := 0.0
	for i in 40:
		total += pts[i].distance_to(pts[i + 1])
	var from := 27.0
	var count := maxi(1, int((total - from * 2) / 12.0) + 1)
	var gap := (total - from * 2) / maxf(1, count - 1) if count > 1 else 0.0
	var out := []
	var run := 0.0
	var want := from if count > 1 else total * 0.5
	for i in 40:
		var d := pts[i].distance_to(pts[i + 1])
		while out.size() < count and want <= run + d + 0.01:
			var x := pts[i].lerp(pts[i + 1], (want - run) / maxf(d, 0.01))
			var ang := fposmod((pts[i + 1] - pts[i]).angle(), PI)
			out.append([x.round(), int(round(ang / PI * 8.0)) % 8])
			want += gap
		run += d
	_links[id] = out
	return out


# ------------------------------------------------------------------ the ring
static func chain(on: CanvasItem, f, lit: Array, col: Color, beat: float) -> void:
	var n: int = f.ring.size()
	var done := {}
	var m: int = f.path.size()
	for i in m:
		var a: int = f.path[i]
		var b: int = f.path[(i + 1) % m]
		var id := mini(a, b) * 10 + maxi(a, b)
		if a == b or done.has(id):
			continue
		done[id] = true
		if f.shape == F.PENDULUM and absi(a - b) != 1:
			continue
		var hot: bool = a in lit and b in lit
		for l: Array in links(f.shape, n, a, b):
			if hot:
				Pic.put(on, "props", "link%d" % l[1], l[0] + Vector2(0, 1), Color(0, 0, 0, 1))
				on.draw_rect(Rect2(l[0] - Vector2(4, 4), Vector2(8, 8)), Color(col, 0.22 + 0.18 * beat))
				Pic.put(on, "props", "link%d" % l[1], l[0], col.lerp(Color.WHITE, 0.35 + 0.4 * beat) * 1.9)
			else:
				Pic.put(on, "props", "link%d" % l[1], l[0])


## What the rune in slot s would do: {"hit", "shield", "burn", "heal", "x"}. `f`: the fight as it will be when the flame is there.
static func worth(f, s: int, here: bool) -> Dictionary:
	var o := {"hit": 0, "shield": 0, "burn": 0, "heal": 0, "cost": 0, "x": ""}
	var r: int = f.ring[s]
	if r >= R.CURSE or f.gone[s] > 0 or f.rust[s] > 0:
		if r == R.CURSE:
			o["cost"] = f.m_curse
		return o
	var c = F.new()
	c.copy(f)
	c.ev = []
	c.e_block = 0
	c.e_hp = 99999
	c.e_max = 99999
	if c.two:
		c.e2_hp = 99999
	if not here:
		c.echo = false
		c.hunger = 0
		c.lap_steps = maxi(1, c.lap_steps)
	c._burn_slot(s, here)
	for e: Array in c.ev:
		match e[0]:
			"hit", "hit2": o["hit"] += e[2]
			"shield": o["shield"] += e[2]
			"ignite": o["burn"] += e[2]
			"heal": o["heal"] += e[2]
			"pay", "fined": o["cost"] += e[2]
	match r & 63:
		25: o["x"] = "x2"
		48: o["x"] = "+%d" % c.hunger
	return o


## The little numbers on a stone.
static func tags(on: CanvasItem, p: Vector2, w: Dictionary, quiet := false) -> void:
	var list := []
	if w["hit"] > 0:
		list.append([str(w["hit"]), Color("ffc0a0")])
	if w["shield"] > 0:
		list.append([str(w["shield"]), Color("a8d4ff")])
	if w["burn"] > 0:
		list.append([str(w["burn"]), Color("ffb030")])
	if w["x"] != "":
		list.append([w["x"], Color("e0b0ff")])
	if w["heal"] > 0 and list.size() < 3:
		list.append(["+%d" % w["heal"], Color("a8e060")])
	if w["cost"] > 0 and list.size() < 3:
		list.append(["-%d" % w["cost"], Color("ff5030")])
	var total := 0
	for x: Array in list:
		total += Pic.width(x[0], 8, true) + 3
	var at := p + Vector2(-total * 0.5, 12)
	for x: Array in list:
		var ww := Pic.width(x[0], 8, true) + 3
		on.draw_rect(Rect2(at.floor(), Vector2(ww, 10)), Pic.BLACK)
		Pic.say(on, x[0], at.floor() + Vector2(2, 1), x[1] if not quiet else x[1].darkened(0.35), 8, 0, true, false)
		at.x += ww


## One slot: the socket, the stone, and everything that's wrong with it.
static func slot(on: CanvasItem, f, s: int, p: Vector2, tint := Color.WHITE, lift := 0.0) -> void:
	var r: int = f.ring[s]
	if f.gone[s] > 0:
		Pic.put(on, "props", "bitten", p)
		Pic.say(on, str(f.gone[s]), p + Vector2(0, -4), Pic.WHITE, 8, 1, true)
		return
	Pic.put(on, "props", "socket", p)
	if r == R.CURSE:
		on.draw_circle(p, 19, Color("3b2160"))
	Pic.rune(on, r, p - Vector2(0, lift), tint)
	if r == R.EGG:
		Pic.put(on, "props", "glue", p)
		Pic.say(on, str(f.egg[s]), p + Vector2(0, 10), Pic.WHITE, 8, 1, true)
	if f.rust[s] > 0:
		Pic.put(on, "props", "rust", p)
	if f.nail[s] > 0:
		Pic.put(on, "props", "nails", p)
		on.draw_rect(Rect2(p + Vector2(11, 9), Vector2(10, 10)), Pic.BLACK)
		Pic.say(on, str(f.nail[s]), p + Vector2(16, 10), Pic.PALE, 8, 1, true, false)
	if f.mute_t > 0 and r < R.CURSE and R.fam(r) == f.mute:
		Pic.icon(on, "mute", p - Vector2(5, 5), Pic.WHITE)
	if f.grow[s] > 0 and r < R.CURSE:
		var t := "+%d" % f.grow[s]
		on.draw_rect(Rect2(p + Vector2(-21, -20), Vector2(Pic.width(t, 8, true) + 2, 9)), Pic.BLACK)
		Pic.say(on, t, p + Vector2(-20, -19), Color("a8e060"), 8, 0, true, false)


## A sign with one of its moves. Returns the place it takes.
static func plate(on: CanvasItem, f, k: int, power: int, c: Vector2, first: bool) -> Rect2:
	var m: Array = f.queue[k]
	var kind: int = m[0]
	var text := ""
	match kind:
		E.HIT, E.GUARD, E.LEECH, E.SPOIL: text = str(power)
		E.COPY: text = "?"
		E.MULTI: text = "%dx%d" % [power, m[2]]
		E.BOTH: text = str(power)
	var sign_: String = MOVES[kind][0]
	if kind == E.HIT and power >= 12:
		sign_ = "slam"
	var w := 15 + (Pic.width(text, 8, true) + 2 if text != "" else 0) + (12 if kind == E.BOTH else 0)
	var r := Rect2((c - Vector2(w, 15) * 0.5).floor(), Vector2(w, 15))
	on.draw_rect(r.grow(1), Pic.BLACK)
	var c3: Array = {"red": ["c93a22", "560d0e", "ffc0a0"], "purple": ["9a64c4", "3b2160", "e6c8ff"], "blue": ["6197d4", "1c3870", "cfe6ff"], "grey": ["6b5f5c", "3a3234", "a39388"]}[sort_of(kind)]
	on.draw_rect(r, Color(c3[0]) if first else Color(c3[0]).darkened(0.35))                # this step's sign is bright, the next ones are dark
	on.draw_rect(r.grow_individual(-1, -1, -1, -1), Color(c3[1]) if first else Color(c3[1]).darkened(0.55))
	var col := Color(c3[2]) if first else Color(c3[2]).darkened(0.12)
	Pic.icon(on, sign_, r.position + Vector2(2, 2), col, false)
	if text != "":
		Pic.say(on, text, r.position + Vector2(15, 4), Pic.WHITE, 8, 0, true)
	if kind == E.BOTH:
		Pic.icon(on, "rust", r.position + Vector2(w - 13, 2), Color("cb9fe6"), false)
	return r


## The mark on a slot that will be attacked: its sign, and in how many steps.
static func mark(on: CanvasItem, p: Vector2, kind: int, k: int, beat: bool) -> void:
	if k == 0:
		Pic.put(on, "props", "claws", p, Color(1, 1, 1, 1) if beat else Color(0.75, 0.6, 0.6))
	var at := p + Vector2(8, -25)
	on.draw_rect(Rect2(at, Vector2(22, 13)).grow(1), Pic.BLACK)
	on.draw_rect(Rect2(at, Vector2(22, 13)), Color("653a94") if beat or k > 0 else Color("9a64c4"))
	Pic.icon(on, "rust" if kind == E.BOTH else MOVES[kind][0], at + Vector2(1, 1), Pic.WHITE, false)
	Pic.say(on, "!" if k == 0 else str(k), at + Vector2(14, 3), Pic.GOLD.lightened(0.4), 8, 0, true)


## The same words everywhere for when something happens. On a mark: ! is this step, 1 is the next, 2 the one after.
static func when(k: int) -> String:
	return "THIS STEP" if k == 0 else ("NEXT STEP" if k == 1 else "IN %d STEPS" % k)


static func explain(f, k: int, power: int) -> String:
	var m: Array = f.queue[k]
	return MOVES[m[0]][1] + ", " + when(k) + ". " + MOVES[m[0]][2].format({"n": power, "t": m[2] if m.size() > 2 else 1, "c": f.m_curse})


# ------------------------------------------------------------------ the bar
const FACE := Vector2(32, 334)
const JAR := Rect2(70, 314, 28, 40)
const YOU := Rect2(118, 312, 80, 44)
const IT := Rect2(445, 312, 186, 44)


static func hand_at(i: int, n: int) -> Vector2:
	if n <= 5:
		return Vector2(230 + i * 45, 334)
	var gap := 180.0 / (n - 1)
	return Vector2(230 + i * gap, 334).round()


static func bar(on: CanvasItem) -> void:
	on.draw_texture(Pic.tex("bar"), Vector2(0, 294))


## pose: "" (looks at the pointer), "x" pain, "g" grin, "dead"
static func face(on: CanvasItem, hp: int, hp_max: int, pose: String, mouse: Vector2) -> void:
	var w := clampi(int((1.0 - hp / float(maxi(1, hp_max))) * 5.0), 0, 4)
	var name_ := "dead" if pose == "dead" else "h%d_%s" % [w, pose if pose != "" else ("l" if mouse.x < 240 else ("r" if mouse.x > 400 else "m"))]
	on.draw_rect(Rect2(8, 313, 48, 42), Color("1c1030") if w < 3 else Color("280608"))
	Pic.put(on, "face", name_, FACE + Vector2(0, -2))
	on.draw_texture_rect_region(Pic.tex("bar"), Rect2(4, 355, 56, 5), Rect2(4, 61, 56, 5))     # the frame's lower edge, over the shoulders


static func jar(on: CanvasItem, hp: float, hp_max: int, later: int, time: float) -> void:
	on.draw_rect(JAR, Color("120808"))
	var h := clampf(hp / hp_max, 0.0, 1.0) * (JAR.size.y - 2)
	for x in int(JAR.size.x):
		var top := JAR.end.y - h + roundf(sin(time * 3.0 + x * 0.45) * 0.9) if h > 1 else JAR.end.y
		var edge := mini(x, int(JAR.size.x) - 1 - x)
		on.draw_rect(Rect2(JAR.position.x + x, top, 1, JAR.end.y - top), Color("560d0e") if edge < 2 else (Color("8f1a14") if edge < 6 else Color("a82418")))
		if h > 1:
			on.draw_rect(Rect2(JAR.position.x + x, top, 1, 1), Color("ef7a4a"))
	if later >= 0 and later != int(hp):
		var y := JAR.end.y - clampf(later / float(hp_max), 0.0, 1.0) * (JAR.size.y - 2)
		for x in range(0, int(JAR.size.x), 3):
			on.draw_rect(Rect2(JAR.position.x + x, roundf(y), 2, 1), Pic.WHITE)
	for i in 5:
		var b := fposmod(time * (6.0 + i * 2.3) + i * 17.0, JAR.size.y)
		if b < h - 2:
			on.draw_rect(Rect2(JAR.position.x + 4 + i * 5, JAR.end.y - floorf(b), 1, 1), Color("ef7a4a"))
	on.draw_rect(Rect2(JAR.position + Vector2(3, 3), Vector2(1, JAR.size.y - 8)), Color(1, 1, 1, 0.22))


static func you(on: CanvasItem, hp: int, hp_max: int, shield: int) -> void:
	Pic.icon(on, "heart", YOU.position + Vector2(5, 8), Color("ef5a3a"))
	Pic.say(on, str(maxi(0, hp)), YOU.position + Vector2(20, 4), Pic.WHITE if hp * 3 > hp_max else Color("ff6040"), 16, 0, true)
	Pic.say(on, "/%d" % hp_max, YOU.position + Vector2(22 + Pic.width(str(maxi(0, hp)), 16, true), 11), Pic.GREY.lightened(0.3))
	Pic.icon(on, "guard", YOU.position + Vector2(5, 27), Color("8fc0f0") if shield > 0 else Pic.GREY)
	Pic.say(on, str(shield), YOU.position + Vector2(20, 24), Color("bcdcff") if shield > 0 else Pic.GREY, 16, 0, true)


static func hand(on: CanvasItem, runes: Array, skip := -1) -> void:
	for i in runes.size():
		if i != skip:
			Pic.rune(on, runes[i], hand_at(i, runes.size()))
