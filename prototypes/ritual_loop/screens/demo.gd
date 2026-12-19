extends "res://prototypes/ritual_loop/screens/fight.gd"
## The game playing itself on the title. It looks three steps ahead, like you could.

var wait := 0.9


func open() -> void:
	g.music("fight%d" % g.run.place())


func tick(dt: float) -> void:
	super(dt)
	if busy or over:
		return
	wait -= dt * g.speed()
	if wait > 0.0:
		return
	if held < 0 and f.swaps > 0 and undo.is_empty() and not closed():
		var m := best(f)
		if m[0] >= 0:
			held = m[1]
			key_slot = m[0]
			_try(m[0])
			wait = 0.55
			return
	if held >= 0:
		drop(key_slot)
		wait = 0.35
		return
	step()
	wait = 0.45


## The swap that looks best three steps on: [slot, hand], or [-1, -1].
static func best(f_) -> Array:
	var out := [-1, -1]
	var top := _worth(f_)
	for s in f_.ring.size():
		if not f_.can_swap(s) or f_.sealed(s):
			continue
		for h in f_.hand.size():
			var c = F.new()
			c.copy(f_)
			c.rec = false
			if c.swap(s, h):
				var v := _worth(c)
				if v > top + 0.5:
					top = v
					out = [s, h]
	return out


static func _worth(f_) -> float:
	var a = f_.ahead(3)
	if a.status() == 2:
		return -999.0
	var r: Array = a.rite()
	return a.hp * 1.3 + a.shield * 0.3 - maxf(0, a.e_hp) - maxf(0, a.e2_hp) - a.burn * -1.5 + r[0] * 5.0 - a.ring.count(R.CURSE) * 6.0


func draw(on: CanvasItem) -> void:
	super(on)
	if int(t * 1.5) % 2 == 0:
		on.draw_rect(Rect2(262, 2, 116, 16), Pic.BLACK)
		Pic.say(on, "PRESS ANYTHING", Vector2(320, 6), Pic.WHITE, 8, 1, true)


func key(_k: int) -> bool:
	return true
