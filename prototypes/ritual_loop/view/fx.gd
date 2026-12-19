extends RefCounted
## Blood, bits, flying numbers, slammed words: everything that moves and doesn't matter to the rules.

const Pic = preload("res://prototypes/ritual_loop/view/pic.gd")
const Fire = preload("res://prototypes/ritual_loop/view/fire.gd")

## What each creature is full of. (Red if it isn't here.)
const INSIDES := {
	"glassgod": ["1f6f80", "8fd8d2", "e4fff4", "8f1a14"], "clockwork": ["6b4208", "dca42c", "fbd666", "560d0e"], "rustcherub": ["6a260a", "d97320", "8f1a14", "a5440f"],
	"moon": ["614436", "bf9f7e", "8f1a14", "e2caa4"], "quiet": ["1a1518", "3a3234", "653a94", "1c1030"], "bookkeeper": ["d9ccb8", "fff8e6", "1a1518", "8f1a14"],
	"tick": ["560d0e", "c93a22", "280608", "8f1a14"], "gnatchoir": ["1f3f1a", "6f9c3a", "8f1a14", "adc95c"], "parasite": ["5a1a44", "c45a8a", "8f1a14", "e899b4"],
}

var bits: Array = []        # [pos, speed, colour, size, floor y, lies still]
var pops: Array = []        # [text, pos, colour, size, age]
var word := ""              # the big word on the screen
var word_t := 0.0
var word_long := 1.0
var word_fire: Fire = null
var rng := RandomNumberGenerator.new()


func clear() -> void:
	bits.clear()
	pops.clear()
	word = ""


func burst(at: Vector2, n: int, who: String, force := 1.0) -> void:
	var cols: Array = INSIDES.get(who, ["8f1a14", "c93a22", "560d0e", "8f1a14"])
	for i in n:
		var a := rng.randf() * TAU
		var v := Vector2(cos(a), sin(a) - 0.7) * rng.randf_range(30, 170) * force
		var big := rng.randf() < 0.18
		bits.append([at + Vector2(rng.randf_range(-26, 26), rng.randf_range(-22, 22)), v, Color(cols[rng.randi() % cols.size()]), 3 if big else (2 if rng.randf() < 0.5 else 1),
			rng.randf_range(212, 290), false])
	while bits.size() > 420:
		bits.pop_front()


func pop(text: String, at: Vector2, col: Color, size := 8) -> void:
	for p: Array in pops:                       # never two on top of each other
		if p[4] < 0.45 and absf(p[1].x - at.x) < 30 and absf(p[1].y - at.y) < size:
			at.y -= size + 2
	pops.append([text, at, col, size, 0.0])


func slam(name_: String, seconds: float) -> void:
	word = name_
	word_t = 0.0
	word_long = seconds
	word_fire = fire_for(name_)


const BY := [2, 3]              # pixels of picture per pixel of fire: the title, every other word
static var _fires := {}


## A word on fire: made once, kept.
static func fire_for(name_: String) -> Fire:
	if not _fires.has(name_):
		var a: Array = Pic.sheet("words")["at"][name_]
		var by := BY[0] if name_ == "ritual_loop" else BY[1]
		@warning_ignore("integer_division")
		var f := Fire.new((int(a[2]) + by - 1) / by, (int(a[3]) + by - 1) / by + 20, 2, 1.25)
		var sheet: Image = Pic.tex("words").get_image()
		if sheet != null:
			if sheet.is_compressed():
				sheet.decompress()
			f.feed(sheet.get_region(Rect2i(a[0], a[1], a[2], a[3])), 20, by)
		_fires[name_] = f
	return _fires[name_]


func tick(dt: float) -> void:
	for b: Array in bits:
		if b[5]:
			continue
		b[1].y += 420.0 * dt
		b[0] += b[1] * dt
		if b[0].y >= b[4] and b[1].y > 0:
			b[0].y = b[4]
			b[5] = true
	for p: Array in pops:
		p[4] += dt
	pops = pops.filter(func(p): return p[4] < 0.95)
	if word != "":
		word_t += dt
		word_fire.strong = 1.0 if word_t < word_long * 0.7 else 0.35
		word_fire.tick(dt)
		if word_t > word_long:
			word = ""


func draw_bits(on: CanvasItem) -> void:
	for b: Array in bits:
		var p: Vector2 = b[0].floor()
		on.draw_rect(Rect2(p, Vector2(b[3] + (1 if b[5] else 0), b[3])), b[2] if not b[5] else b[2].darkened(0.25))


func draw_pops(on: CanvasItem) -> void:
	for p: Array in pops:
		if p[4] > 0.75 and int(p[4] * 30.0) % 2 == 0:
			continue
		var up: float = minf(1.0, p[4] * 5.0) * 10.0 + p[4] * 8.0
		var at: Vector2 = p[1] - Vector2(0, up)
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)]:
			Pic.say(on, p[0], at + d * (2 if p[3] > 8 else 1), Pic.BLACK, p[3], 1, true, false)
		Pic.say(on, p[0], at, p[2], p[3], 1, true)


## The word slams in from far too big, in three hard steps, and burns.
func draw_word(on: CanvasItem, c: Vector2) -> void:
	if word == "":
		return
	var a: Array = Pic.sheet("words")["at"][word]
	var big := 2.0 if word_t < 0.05 else (1.5 if word_t < 0.10 else 1.0)
	var size := Vector2(a[2], a[3]) * big
	var at := (c - size * 0.5).floor()
	if big == 1.0 and word_fire.tex != null:
		on.draw_texture_rect(word_fire.tex, Rect2(at - Vector2(0, 60), Vector2(word_fire.w, word_fire.h) * 3), false)
	if word_t > word_long * 0.8 and int(word_t * 30.0) % 2 == 0:
		return
	on.draw_texture_rect_region(Pic.tex("words"), Rect2(at, size), Rect2(a[0], a[1], a[2], a[3]), Color(1.5, 1.35, 1.2) if word_t < 0.16 else Color(1.15, 1.1, 1.05))
