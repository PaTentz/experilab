extends "res://prototypes/ritual_loop/view/screen.gd"
## The fight. The rules (rules/fight.gd) do a whole step at once and say what happened; this plays it back, blow by blow.
## `f` is the truth, `shown` is what you've been shown so far, `look` is what you'd get if you dropped the rune you hold.

const T = preload("res://prototypes/ritual_loop/view/table.gd")
const Gore = preload("res://prototypes/ritual_loop/view/fx.gd")

var f                          # the fight
var shown                      # what the screen says now
var look = null                # f with the swap you're pointing at
var fut: Array = []            # look (or f) now, and 1, 2, 3 steps on
var plain_fut: Array = []      # the same without the swap
var vals: Array = []           # what each stone would do
var said: Array = [0, 0, 0, 0, 0, 0]        # the top right corner: steps ahead, how it stands then, your blood now and then, its health now and then
var undo: Array = []           # fights before each swap of this step
var held := -1                 # the rune you picked up: hand index (Closed Hand: slot)
var drag := false
var key_slot := -1             # the slot the arrow keys point at while you hold a rune
var plan: Array = []           # [seconds from now, what to do]
var busy := false
var over := false
var fx: Gore
var pose := "idle"
var pose_t := 0.0
var flare: Array = []          # per slot: how bright it just burned
var lit_all := 0.0             # a rite: everything burns
var face := ""
var face_t := 0.0
var pain := 0                  # the worst single blow this fight
var dying := -1.0
var hint := {}                 # what the teacher is saying
var shake := Vector2.ZERO


func _init(main = null) -> void:
	super(main)
	if g == null:
		return
	f = g.run.fight
	fx = Gore.new()
	shown = F.new()
	shown.copy(f)
	flare.resize(16)
	flare.fill(0.0)
	_think()


func open() -> void:
	g.music("boss%d" % g.run.place() if f.boss else "fight%d" % g.run.place())
	g.see_beast(f.key)
	if f.steps == 0:
		g.play("roar")
		pose = "atk"
		pose_t = -0.15
	_teach()


# ------------------------------------------------------------------ what would happen
func closed() -> bool:
	return f.shape == F.CLOSED


func _think() -> void:
	var base = look if look != null else f
	fut = _ahead(base)
	plain_fut = fut if look == null else _ahead(f)
	var last = fut[-1]
	said = [fut.size() - 1, last.status(), maxi(0, f.hp), maxi(0, last.hp), maxi(0, f.e_hp) + maxi(0, f.e2_hp), maxi(0, last.e_hp) + maxi(0, last.e2_hp)]
	vals = []
	for s in base.ring.size():
		var k := -1
		for i in fut.size() - 1:
			if fut[i].flame == s or (base.shape == F.TWINS and fut[i].opp[fut[i].flame] == s):
				k = i
				break
		vals.append(T.worth(fut[k] if k >= 0 else base, s, k >= 0 and fut[k].flame == s))


func _ahead(a) -> Array:
	var out := [a]
	for k in 2 if f.hides else 3:
		if out[-1].status() != 0:
			break
		var c = F.new()
		c.copy(out[-1])
		c.rec = false
		c.blind = true
		c.step()
		out.append(c)
	return out


func _try(slot: int) -> void:
	var want := ""
	if held >= 0 and slot >= 0 and not busy:
		want = "%d>%d" % [held, slot]
	if want == _tried:
		return
	_tried = want
	look = null
	if want != "":
		var c = F.new()
		c.copy(f)
		c.rec = false
		if (c.swap_slots(held, slot) if closed() else c.swap(slot, held)):
			look = c
	_think()

var _tried := ""


func fresh() -> void:
	look = null
	_tried = ""
	_think()


# ------------------------------------------------------------------ doing
func can_hold(i: int) -> bool:
	if busy or over or f.swaps <= 0:
		return false
	if closed():
		return i >= 0 and i < f.ring.size() and f.can_swap(i)
	return i >= 0 and i < f.hand.size() and f.hand[i] < R.CURSE


func hold(i: int) -> void:
	if held == i:
		held = -1
		g.play("down")
	elif can_hold(i):
		held = i
		key_slot = -1
		g.play("pick")
		g.see_rune(f.ring[i] if closed() else f.hand[i])
	else:
		g.play("no")
		if f.swaps <= 0:
			g.note("You already swapped this step. SPACE to go on, Z to take it back.")
		elif closed() and i < f.ring.size():
			g.note(_why_not(i))
		elif i < f.hand.size():
			g.note("You can't use a curse. It's gone when the fight is over.")
	fresh()


func drop(slot: int) -> void:
	if held < 0:
		return
	var before = F.new()
	before.copy(f)
	var ok: bool = f.swap_slots(held, slot) if closed() else f.swap(slot, held)
	if ok:
		undo.append(before)
		g.play("drop")
		shown.copy(f)
		held = -1
		g.did("swap")
	else:
		g.play("no")
		g.note(_why_not(slot))
		held = -1
	drag = false
	fresh()
	_teach()


func _why_not(slot: int) -> String:
	if f.gone[slot] > 0:
		return "That slot has been eaten. It grows back in %s." % plural(f.gone[slot], "step")
	if f.nail[slot] > 0:
		return "That slot is nailed shut for %s more." % plural(f.nail[slot], "step")
	if f.sealed(slot):
		return "The rune the flame is on is LOCKED. Change the ones ahead of it."
	return "You already swapped this step. SPACE to go on, Z to take it back."


func take_back() -> void:
	if busy or undo.is_empty():
		g.play("no")
		return
	f.copy(undo.pop_back())
	shown.copy(f)
	held = -1
	g.play("down")
	fresh()
	_teach()


func step() -> void:
	if over:
		return
	if busy:
		_finish()
		if over:
			return
	var wait: String = g.teacher.waits(self)
	if wait != "":
		g.play("no")
		g.note(wait)
		return
	held = -1
	look = null
	undo = []
	if g.cheats.get("bone", false):
		f.hp = f.hp_max
	var was_steps: int = f.steps
	var flame: int = f.flame
	var ev: Array = f.step()
	f.ev = []
	g.run.lap_log.append({"step": was_steps + 1, "rune": shown.ring[flame], "slot": flame, "hp": f.hp, "was": shown.hp, "what": ev.duplicate(true)})
	if g.run.lap_log.size() > 8:
		g.run.lap_log.pop_front()
	_play_back(ev)
	g.save_night()


# ------------------------------------------------------------------ playing a step back
func _at(slot: int) -> Vector2:
	return T.places(f.shape, f.ring.size())[slot] if slot >= 0 and slot < f.ring.size() else T.MID


func _play_back(ev: Array) -> void:
	busy = true
	plan = []
	var t_ := 0.0
	var last_was_fire := false
	var chain := 0
	for e: Array in ev:
		var kind: String = e[0]
		var slot: int = e[1]
		var n: int = e[2]
		var long := 0.0
		match kind:
			"fire":
				chain += 1
				long = 0.10
			"hit", "hit2": long = 0.13 if n < 12 else 0.20
			"guarded", "norite": long = 0.04
			"shield", "ignite", "heal": long = 0.08
			"burn": long = 0.06
			"rite": long = 0.85
			"attack": long = 0.26
			"blocked": long = 0.07
			"hurt": long = 0.22
			"phase": long = 0.9
			"debt": long = 0.7
			"rest": long = 0.05
			_: long = 0.20
		if kind == "attack" or (not last_was_fire and kind == "guard"):
			t_ += 0.04
		last_was_fire = kind == "fire"
		plan.append([t_, _show_one.bind(kind, slot, n, chain)])
		t_ += long
	plan.append([t_ + 0.05, _finish])


func _show_one(kind: String, slot: int, n: int, chain: int) -> void:
	var p := _at(slot if kind not in ["rite", "stolen"] else -1)          # (for these two it isn't a slot: a family, a place in your hand)
	match kind:
		"fire":
			flare[slot] = 1.0
			g.rune_sound(n, chain - 1)
		"hit", "hit2":
			if kind == "hit":
				shown.e_hp -= n
			else:
				shown.e2_hp -= n
			_ouch(n, kind == "hit2")
		"guarded":
			shown.e_block = maxi(0, shown.e_block - n)
			fx.pop("blocks %d" % n, T.MID + Vector2(0, -20), Color("a3cbee"))
			g.play("clang")
		"shield":
			shown.shield += n
			fx.pop("+%d" % n, Vector2(158, 330), Color("bcdcff"), 16 if n >= 10 else 8)
			g.play("shield")
		"ignite":
			shown.burn = mini(F.BURN_CAP, shown.burn + n)
			fx.pop("+%d burn" % n, T.MID + Vector2(0, 26), Color("ffb030"))
			g.play("ignite")
		"burn":
			g.play("sizzle")
		"heal":
			shown.hp = mini(shown.hp_max, shown.hp + n)
			fx.pop("+%d" % n, Vector2(150, 306), Color("a8e060"), 16)
			g.play("heal")
		"rite":
			lit_all = 0.95
			fx.slam(F.RITE_NAMES[n].to_lower(), 0.95)
			g.flash(0.0, 0.75)
			g.jolt(5)
			g.play("rite%d" % n)
			face = "g"
			face_t = 1.2
			g.did("rite")
		"norite":
			g.play("norite")
			fx.pop("NO RITE", T.MID + Vector2(0, 60), Pic.GREY.lightened(0.2))
		"attack":
			pose = "atk"
			pose_t = 0.0
			g.play("swing")
		"blocked":
			shown.shield = maxi(0, shown.shield - n)
			fx.pop("blocked %d" % n, Vector2(158, 330), Color("8fc0f0"))
			g.play("clang")
		"hurt", "curse", "fined":
			shown.hp -= n
			pain = maxi(pain, n)
			fx.pop("-%d" % n, Vector2(150, 306), Color("ff6040"), 16)
			g.flash(clampf(0.25 + n * 0.05, 0.3, 1.0), 0.0)
			g.jolt(2 + mini(5, n / 3))
			g.play("hurt_big" if n >= 10 else "hurt")
			face = "x"
			face_t = 0.5
			if kind == "curse":
				fx.pop("CURSE", p, Color("cb9fe6"))
				g.play("scream")
				shown.ring[slot] = f.ring[slot]
			elif kind == "fined":
				fx.pop("FINED", p, Pic.WHITE)
			if n >= 10:
				g.freeze(0.06)
		"pay":
			shown.hp = maxi(1, shown.hp - n)
			fx.pop("-%d" % n, Vector2(150, 306), Color("f06a94"), 8)
			g.play("pay")
		"guard":
			shown.e_block = n
			fx.pop("GUARD %d" % n, T.MID + Vector2(0, -40), Color("a3cbee"))
			g.play("guard")
		"drinks":
			shown.e_hp = mini(shown.e_max, shown.e_hp + n)
			fx.pop("drinks %d" % n, T.MID, Color("c93a22"))
			g.play("drink")
		"hatch":
			_sync(slot)
			shown.e_hp = mini(shown.e_max, shown.e_hp + n)
			fx.pop("HATCHED", p, Color("cb9fe6"))
			g.play("scream")
		"phase":
			fx.burst(T.MID, 60, f.key, 1.3)
			g.flash(0.0, 0.9)
			g.jolt(7)
			g.play("roar")
			g.note("It tears something off itself. From now on it has other moves.")
			pose = "hurt"
			pose_t = -0.5
		"debt":
			shown.hp = 1
			g.flash(0.0, 1.0)
			g.play("rite1")
			g.note("UNPAID DEBT: you should be dead. You keep 1 blood.")
		"turn", "turned":
			shown.dir = -shown.dir
			fx.pop("THE FLAME TURNS", T.MID + Vector2(0, 50), Color("cb9fe6") if kind == "turned" else Pic.WHITE)
			g.play("turn")
		"stolen":
			fx.pop("STOLEN", T.hand_at(slot, shown.hand.size()) - Vector2(0, 24), Color("cb9fe6"))
			if slot < shown.hand.size():
				shown.hand.remove_at(slot)
			g.play("steal")
		"returned":
			shown.hand.assign(f.hand)
			fx.pop("IT DROPS YOUR RUNES", T.MID + Vector2(0, -50), Pic.WHITE)
			g.play("heal")
		"muted":
			shown.mute = n
			shown.mute_t = f.mute_t
			fx.pop("%s GOES SILENT" % R.FAMILIES[n], T.MID + Vector2(0, 50), Color("cb9fe6"))
			g.play("mute")
		"hooked":
			_sync(slot)
			_sync(n)
			for s in [slot, n]:
				fx.pop("HOOKED", _at(s), Color("cb9fe6"))
			g.play("nail")
		"bounce":
			fx.pop("BOUNCED", p, Pic.WHITE)
			g.play("clang")
		"hushed":
			fx.pop("HUSHED", T.MID + Vector2(0, -50), Color("cb8ff0"))
			g.play("mute")
		"spoiled":
			fx.pop("ITS RITE IS SPOILED", T.MID + Vector2(0, -50), Pic.WHITE)
			g.play("norite")
		"become":
			shown.ring[slot] = n
			fx.pop(R.title(n).to_upper(), p, Color("a8e060"))
		"misfire", "dud", "silent":
			_sync(slot)
			fx.pop({"misfire": "RUSTED: NOTHING", "dud": "NOTHING", "silent": "SILENT"}[kind], p, Pic.PALE)
			g.play("dud")
		"rust", "nail", "cursed", "egg", "bitten", "eaten", "purged":
			_sync(slot)
			fx.pop({"rust": "RUST", "nail": "NAILED", "cursed": "CURSED", "egg": "AN EGG", "bitten": "EATEN", "eaten": "ASH", "purged": "PURGED"}[kind], p,
				Pic.WHITE if kind in ["purged", "eaten"] else Color("cb9fe6"))
			g.play({"rust": "rust", "nail": "nail", "cursed": "curse", "egg": "egg", "bitten": "bite", "eaten": "bite", "purged": "heal"}[kind])
			if kind not in ["purged", "eaten"]:
				g.did("attacked")


## One slot catches up with the truth.
func _sync(s: int) -> void:
	for k in ["ring", "grow", "age", "rust", "nail", "egg", "gone", "moved"]:
		shown.get(k)[s] = f.get(k)[s]


func _ouch(n: int, left: bool) -> void:
	var at := T.MID + Vector2((-56 if left else 56) if f.two else 0, 0)
	fx.burst(at, clampi(5 + n * 2, 6, 60), f.key, 0.7 + minf(1.0, n / 30.0))
	fx.pop(str(n), at + Vector2(0, -34), Color("fff0c0") if n < 20 else Color("ffcc3c"), 8 if n < 8 else (16 if n < 30 else 24))
	pose = "hurt"
	pose_t = 0.0
	g.play("hit_big" if n >= 18 else ("hit" if n >= 6 else "hit_small"))
	if n >= 12:
		g.jolt(2 + mini(4, n / 12))
		g.freeze(0.045)


func _finish() -> void:
	plan = []
	busy = false
	lit_all = minf(lit_all, 0.3)
	shown.copy(f)
	fresh()
	match f.status():
		1:
			over = true
			dying = 0.0
			face = "g"
			face_t = 9.0
			fx.burst(T.MID, 70, f.key, 1.2)
			g.flash(0.0, 0.8)
			g.jolt(6)
			g.play("death")
			g.music("")
			plan = [[0.12, _more_mess], [0.3, _more_mess], [1.25, func(): g.fight_over()]]
		2:
			over = true
			face = "dead"
			face_t = 99.0
			g.flash(1.0, 0.0)
			g.jolt(8)
			g.play("you_die")
			g.music("")
			fx.slam("dead", 1.9)
			plan = [[1.9, func(): g.fight_over()]]
		_:
			_teach()


func _more_mess() -> void:
	fx.burst(T.MID + Vector2(0, 14), 45, f.key, 1.0)
	g.play("hit_big")


func tick(dt: float) -> void:
	super(dt)
	dt *= g.speed()
	if g.held_space and not over and f.steps > 0:
		dt *= 1.7
	for p: Array in plan:
		p[0] -= dt
	while not plan.is_empty() and plan[0][0] <= 0.0:
		var p: Array = plan.pop_front()
		p[1].call()
	if not busy and not over and g.held_space and g.space_t > 0.35 and held < 0 and g.over == null:
		step()
	pose_t += dt
	if pose == "atk" and pose_t > 0.34 or pose == "hurt" and pose_t > 0.17:
		pose = "idle"
	for i in flare.size():
		flare[i] = maxf(0.0, flare[i] - dt * 3.2)
	lit_all = maxf(0.0, lit_all - dt)
	face_t -= dt
	if face_t <= 0.0:
		face = ""
	if dying >= 0.0:
		dying += dt
	fx.tick(dt)


# ------------------------------------------------------------------ drawing
func draw(on: CanvasItem) -> void:
	room(on)
	var s = look if look != null else shown
	var P: Array = T.places(s.shape, s.ring.size())
	var beat := 0.5 + 0.5 * sin(t * 6.0)
	var rite: Array = s.rite()
	var col: Color = Pic.FAM[rite[1]] if rite[1] >= 0 else Pic.GOLD
	_circle_on_floor(on, s)
	T.chain(on, s, rite[2] if rite[0] != F.RITE_NONE else [], col, beat)
	fx.draw_bits(on)
	_creature(on)
	# the stones
	var aim := _slot_under(g.mouse) if not g.by_keys else key_slot
	for i in s.ring.size():
		var p: Vector2 = P[i]
		var on_fire: bool = not over and (i == s.flame or (s.shape == F.TWINS and i == s.opp[s.flame]))
		if on_fire or lit_all > 0.0:
			_fire_at(on, p, g.flame.tex, Color(1.0, 0.45, 0.08))
		if s.foe == i:
			_fire_at(on, p, g.cold_flame.tex, Color(0.5, 0.9, 0.3))
		var tint := Color.WHITE
		if flare[i] > 0.0:
			tint = Color.WHITE.lerp(Color(2.2, 1.9, 1.5), flare[i])
		var can: bool = held < 0 or (f.can_swap(i) and i != (held if closed() else -1))
		if held >= 0 and not can:
			tint = Color(0.45, 0.42, 0.45)
		if i in rite[2] and rite[0] != F.RITE_NONE and held < 0:
			on.draw_circle(p, 26, Color(col, 0.14 + 0.12 * beat))
		T.slot(on, s, i, p, tint, 1.0 if flare[i] > 0.5 else 0.0)
		if on_fire or lit_all > 0.0 or s.foe == i:
			var lick: Texture2D = g.cold_flame.tex if s.foe == i and not on_fire else g.flame.tex
			on.draw_texture_rect_region(lick, Rect2(p + Vector2(-26, 4), Vector2(52, 24)), Rect2(0, 24, 44, 24))
		if closed() and held == i and look == null:
			_frame(on, p, Pic.GOLD)
		if held >= 0 and can:
			_frame(on, p, Pic.GOLD if aim == i else Color("917058"))
		elif held >= 0:
			Pic.icon(on, "lock", p + Vector2(-5, -6), Pic.PALE)
		if not busy and not over:
			T.tags(on, p, vals[i])
		var say := ""
		if g.pointing(Rect2(p - Vector2(T.REACH, T.REACH), Vector2(T.REACH, T.REACH) * 2)):
			say = _about_slot(s, i)
		spot(Rect2(p - Vector2(T.REACH, T.REACH), Vector2(T.REACH, T.REACH) * 2), "slot%d" % i, _click_slot.bind(i), say, held >= 0 or closed())
	if not busy and not over:
		_plates(on, P)
	fx.draw_pops(on)
	rite_panel(on, s, rite, col, true)
	charm_row(on)
	_right(on)
	_bar(on, s)
	fx.draw_word(on, T.MID)
	if held >= 0 and not g.by_keys:
		Pic.rune(on, f.ring[held] if closed() else f.hand[held], g.mouse + Vector2(0, -6))
	if not hint.is_empty() and not over:
		_draw_hint(on)


## The flame: big behind the stone, a little of it in front, light on the floor.
func _fire_at(on: CanvasItem, p: Vector2, tex: Texture2D, col: Color) -> void:
	for r in [44, 37, 31]:
		on.draw_circle(p, r + (1 if int(t * 11.0) % 3 == 0 else 0), Color(col, 0.10))
	on.draw_texture_rect(tex, Rect2(p + Vector2(-38, -62), Vector2(76, 82)), false)


func _frame(on: CanvasItem, p: Vector2, col: Color) -> void:
	for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var c := p + d * 23
		on.draw_rect(Rect2(c - Vector2(7 if d.x > 0 else 0, 1), Vector2(7, 2)), col)
		on.draw_rect(Rect2(c - Vector2(1, 7 if d.y > 0 else 0), Vector2(2, 7)), col)


func _circle_on_floor(on: CanvasItem, s) -> void:
	if s.shape == F.PENDULUM or s.shape == F.EIGHT:
		return
	for i in 120:                          # chalk, rubbed thin in places
		var a := i * TAU / 120.0
		if (i * 7) % 11 < 8:
			on.draw_rect(Rect2((T.MID + Vector2(sin(a) * 118.0, -cos(a) * 80.0)).floor(), Vector2(2, 1)), Color(0.85, 0.8, 0.72, 0.20))


func _creature(on: CanvasItem) -> void:
	var a := 0
	var name_ := ""
	if dying >= 0.0 and f.status() == 1:
		name_ = "dead_%d" % mini(4, int(dying / 0.15))
		if dying > 1.0:
			return
	else:
		var left: float = shown.e_hp / float(shown.e_max)
		if f.two:
			a = 1 if shown.e_hp <= 0 else (2 if shown.e2_hp <= 0 else 0)
		else:
			a = 0 if left > 0.62 else (1 if left > 0.28 else 2)
		match pose:
			"atk": name_ = "atk%d_%d" % [a, 0 if pose_t < 0.07 else 1]
			"hurt": name_ = "hurt%d_0" % a
			_: name_ = "idle%d_%d" % [a, int(t * 5.0) % 4]
	var at := T.MID + Vector2(0, 4)
	if pose == "atk" and pose_t >= 0.07:
		at.y += 5
	elif pose == "hurt":
		at += Vector2(3 if int(pose_t * 40.0) % 2 == 0 else -3, -2)
	var k := 1.0
	if shown.burn > 0:
		k = 1.1
	if g.cheats.has("bighead"):
		var s: Dictionary = Pic.sheet(f.key)
		if s["at"].has(name_):
			var r: Array = s["at"][name_]
			on.draw_texture_rect_region(Pic.tex(f.key), Rect2(at - Vector2(r[2], r[3]) * 0.8, Vector2(r[2], r[3]) * 1.6), Rect2(r[0], r[1], r[2], r[3]))
		return
	Pic.put(on, f.key, name_, at, Color(k, k * 0.98, k * 0.95))
	if shown.burn > 0 and dying < 0.0:            # it's on fire
		var n := clampi(shown.burn / 4 + 1, 1, 4)
		for i in n:
			on.draw_texture_rect(g.flame.tex, Rect2((T.MID + Vector2(-44 + i * 88.0 / maxi(1, n - 1) if n > 1 else 0.0, 16 + (i % 2) * 12) - Vector2(11, 20)).floor(), Vector2(22, 24)), false)


func _plates(on: CanvasItem, P: Array) -> void:
	var taken: Array = []
	var blink := int(t * 5.0) % 2 == 0
	for k in range(fut.size() - 1, -1, -1):
		if k >= mini(3, f.queue.size()) or (f.hides and k == 2) or fut[k].status() != 0:
			continue
		var now = fut[k]
		var m: Array = now.queue[0]
		var kind: int = m[0]
		var p: Vector2 = P[now.flame]
		var out := T.out_of(f.shape, p)
		var power: int = now.move_power(0)
		var half := 16.0 if kind != E.MULTI else 22.0
		var c := p + out * (24.0 + half * absf(out.x) + 8.0 * absf(out.y))
		for r: Rect2 in taken:
			if r.grow(2).intersects(Rect2(c - Vector2(half, 8), Vector2(half * 2, 16))):
				c = r.get_center() + Vector2(0, 18 if c.y > 60 else -18)
		c.y = clampf(c.y, 10, 284)
		var r := T.plate(on, now, 0, power, c, k == 0)
		taken.append(r)
		if g.pointing(r.grow(2)):
			tip = T.explain(f, k, power) if k < f.queue.size() else ""
		# what it will do to your ring
		if kind == E.STEAL and not closed():
			var i: int = now.steal_target(0)
			if i >= 0 and i < now.hand.size():
				var h := T.hand_at(i, now.hand.size())
				T.mark(on, h + Vector2(0, 2), kind, k, blink)
		elif m[3] >= 0 and kind != E.STEAL:
			T.mark(on, P[m[3]], kind, k, blink)
			if kind == E.SHUFFLE:
				T.mark(on, P[now.hook(0)], kind, k, blink)


func _about_slot(s, i: int) -> String:
	var r: int = s.ring[i]
	var out := rune_line(r)
	if s.gone[i] > 0:
		return "EATEN. The flame skips this slot. It grows back in %s." % plural(s.gone[i], "step")
	if s.rust[i] > 0:
		out += " RUSTED: nothing happens here once."
	if s.nail[i] > 0:
		out += " NAILED SHUT for %s." % plural(s.nail[i], "step")
	if s.grow[i] > 0 and r < R.CURSE:
		out += " +%d POWER from other runes." % s.grow[i]
	if r == R.CURSE:
		out += " It costs %d." % s.m_curse
	if s.sealed(i):
		out += " LOCKED: it goes off this step."
	for k in mini(fut.size() - 1, f.queue.size()):
		var q: Array = f.queue[k]
		if q[3] == i and q[0] != E.STEAL or q[0] == E.SHUFFLE and f.hook(k) == i:
			out += " %s: %s!" % [T.when(k), T.MOVES[q[0]][1]]
	return out


## Where it's all going, top right. And the big button.
func _right(on: CanvasItem) -> void:
	var box := Rect2(520, 7, 114, 92)
	Pic.panel(on, box, Color("1c1416") if look == null else Color("2a1c08"))
	var k: int = said[0]
	Pic.say(on, "IN %s" % plural(k, "STEP").to_upper(), box.position + Vector2(5, 5), Pic.GOLD, 8, 0, true)
	var st: int = said[1]
	Pic.icon(on, "heart", box.position + Vector2(5, 20), Color("ef5a3a"))
	if st == 2:
		Pic.say(on, "YOU DIE", box.position + Vector2(20, 20), Color("ff5030") if int(t * 6.0) % 2 == 0 else Pic.WHITE, 8, 0, true)
	else:
		Pic.say(on, "%d" % said[2], box.position + Vector2(20, 22), Pic.PALE)
		Pic.icon(on, "step", box.position + Vector2(45, 20), Pic.GREY)
		Pic.say(on, "%d" % said[3], box.position + Vector2(60, 18), Pic.WHITE if said[3] >= said[2] else Color("ff9070"), 16, 0, true)
	Pic.icon(on, "skull", box.position + Vector2(5, 42), Pic.PALE)
	var mine: int = said[4]
	var then: int = said[5]
	if st == 1:
		Pic.say(on, "IT DIES", box.position + Vector2(20, 42), Color("a8e060") if int(t * 6.0) % 2 == 0 else Pic.WHITE, 8, 0, true)
	else:
		Pic.say(on, "%d" % mine, box.position + Vector2(20, 44), Pic.PALE)
		Pic.icon(on, "step", box.position + Vector2(45, 42), Pic.GREY)
		Pic.say(on, "%d" % then, box.position + Vector2(60, 40), Pic.WHITE, 16, 0, true)
	if look != null:
		var a: int = said[3] - maxi(0, plain_fut[-1].hp)
		var b: int = then - maxi(0, plain_fut[-1].e_hp) - maxi(0, plain_fut[-1].e2_hp)
		Pic.say(on, "This swap:", box.position + Vector2(5, 62), Pic.PALE)
		Pic.say(on, "you %+d  it %+d" % [a, b], box.position + Vector2(5, 73), Color("a8e060") if a - b > 0 else (Color("ff9070") if a - b < 0 else Pic.PALE), 8, 0, true)
	else:
		Pic.say(on, "if you change", box.position + Vector2(5, 62), Pic.GREY.lightened(0.2))
		Pic.say(on, "nothing more.", box.position + Vector2(5, 73), Pic.GREY.lightened(0.2))
	if g.pointing(box):
		tip = "Your blood and the creature's health, %s from now, if you change nothing more. This is never wrong." % plural(k, "step")
	if f.drops > 0 and not f.stolen.is_empty():
		Pic.say(on, "STOLEN: %d" % f.stolen.size(), Vector2(583, 106), Color("cb9fe6"), 8, 1, true)
	if over:
		return
	button(on, Rect2(532, 262, 102, 24), "STEP", step, "One step: the rune the flame is on goes off, then the creature makes its move. Or press SPACE. Hold it to keep going.", false, 16)
	button(on, Rect2(532, 240, 49, 16), "UNDO", take_back, "Take back your swap. Or press Z.", undo.is_empty())
	button(on, Rect2(585, 240, 49, 16), "MENU", g.pause, "Or press ESC.")


func _bar(on: CanvasItem, s) -> void:
	T.bar(on)
	T.face(on, s.hp, s.hp_max, face, g.mouse)
	T.jar(on, s.hp, s.hp_max, fut[-1].hp if not busy and not over else -1, g.time)
	T.you(on, s.hp, s.hp_max, s.shield)
	if not closed():
		for i in s.hand.size():
			var p := T.hand_at(i, s.hand.size())
			var r: int = s.hand[i]
			var hot := false
			if not over:
				hot = spot(Rect2(p - Vector2(20, 20), Vector2(40, 40)), "hand%d" % i, _click_hand.bind(i), rune_line(r) if look == null else "")
			if held == i and g.by_keys:          # no pointer to carry it: it stays where it is, with a frame
				_frame(on, p, Pic.GOLD)
			elif held == i and look == null:
				continue
			Pic.rune(on, r, p - Vector2(0, 3 if hot and held < 0 else 0), Color.WHITE if f.swaps > 0 or busy else Color(0.6, 0.6, 0.62))
			Pic.say(on, str(i + 1), p + Vector2(-19, 11), Pic.GOLD, 8, 0, true)
		if f.swaps <= 0 and not busy and not over:
			Pic.say(on, "SWAPPED", Vector2(320, 331), Pic.GOLD, 8, 1, true)
	else:
		on.draw_rect(Rect2(212, 314, 216, 40), Color("120b0c"))
		Pic.say(on, "NO HAND", Vector2(320, 318), Pic.GOLD, 8, 1, true)
		Pic.say(on, "Click two runes in your ring:", Vector2(320, 330), Pic.PALE, 8, 1)
		Pic.say(on, "they trade places.", Vector2(320, 341), Pic.PALE, 8, 1)
	# it
	var b := T.IT
	var name_: String = E.T[f.key]["name"]
	if f.crowned >= 0:
		Pic.icon(on, "crown", b.position + Vector2(4, 1), Pic.GOLD)
	Pic.say(on, name_, b.position + Vector2(18 if f.crowned >= 0 else 5, 4), Pic.WHITE, 8, 0, Pic.width(name_, 8, true) < 164)
	if f.two:
		_health(on, Rect2(b.position + Vector2(5, 15), Vector2(86, 10)), s.e2_hp, s.e_max, fut[-1].e2_hp)
		_health(on, Rect2(b.position + Vector2(95, 15), Vector2(86, 10)), s.e_hp, s.e_max, fut[-1].e_hp)
	else:
		_health(on, Rect2(b.position + Vector2(5, 15), Vector2(176, 10)), s.e_hp, s.e_max, fut[-1].e_hp)
	var x := b.position.x + 5
	var y := b.position.y + 29
	for q: Array in [["burn", s.burn, Color("ffb030")], ["guard", s.e_block, Color("a3cbee")], ["leech", s.swell, Color("ef5a3a")]]:
		if q[1] > 0:
			Pic.icon(on, q[0], Vector2(x, y), q[2])
			Pic.say(on, str(q[1]), Vector2(x + 14, y + 2), q[2], 8, 0, true)
			x += 20 + Pic.width(str(q[1]), 8, true)
	if s.hexed:
		Pic.say(on, "HEXED", Vector2(x, y + 2), Color("f06a94"), 8, 0, true)
	# the candle: how angry, how soon angrier
	var to_next: int = f.m_anger - s.steps % f.m_anger
	var ax := b.end.x - 64
	Pic.icon(on, "anger", Vector2(ax, y), Color("ff9a70"))
	Pic.say(on, "+%d" % s.anger(), Vector2(ax + 14, y + 2), Color("ff9a70"), 8, 0, true)
	for i in mini(10, to_next):
		on.draw_rect(Rect2(ax + 32 + i * 3, y + 3, 2, 6), Color("e4c78a"))
	on.draw_rect(Rect2(ax + 32 + mini(10, to_next) * 3 - 3, y, 2, 3), Pic.FIRE)
	if g.pointing(Rect2(ax, y - 2, 64, 16)):
		tip = "ANGER: every hit does %d more damage than normal. In %s that goes up by 1." % [s.anger(), plural(to_next, "step")]
	elif g.pointing(Rect2(b.position.x, y - 2, 60, 16)) and s.burn > 0:
		tip = "BURN: the creature takes %d damage every step, and 1 less each time. (%d at most.)" % [s.burn, F.BURN_CAP]
	elif g.pointing(b):
		tip = _trick()
	if g.pointing(Rect2(T.YOU.position, Vector2(80, 22))) or g.pointing(T.JAR):
		tip = "Your blood. At 0 the night is over. The jar shows how much you can hold. You also pay with it."
	elif g.pointing(Rect2(T.YOU.position + Vector2(0, 22), Vector2(80, 22))):
		tip = "SHIELD takes hits for you. Half of it fades after every step, so saving it up doesn't work."
	elif g.pointing(Rect2(5, 311, 54, 46)):
		tip = "You. You've looked better."
	if tip == "" and g.pointing(Rect2(250, 90, 140, 110)):
		tip = _trick()


func _trick() -> String:
	var d: Dictionary = E.T[f.key]
	var s: String = d["name"] + ": " + d["text"]
	if f.crowned >= 0:
		s += " CROWNED: more health, and %s." % E.CROWN_TRICKS[f.crowned]
	return s


func _health(on: CanvasItem, r: Rect2, hp: int, hp_max: int, later: int) -> void:
	on.draw_rect(r.grow(1), Pic.BLACK)
	on.draw_rect(r, Color("2c120c"))
	var w := floorf(r.size.x * clampf(hp / float(hp_max), 0, 1))
	on.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), Color("c93a22"))
	on.draw_rect(Rect2(r.position, Vector2(w, 2)), Color("ef7a4a"))
	if not busy and later < hp:
		var l := floorf(r.size.x * clampf(later / float(hp_max), 0, 1))
		on.draw_rect(Rect2(r.position + Vector2(l, 0), Vector2(w - l, r.size.y)), Color("8f1a14") if int(t * 4.0) % 2 == 0 else Color("a5440f"))
	Pic.say(on, "%d/%d" % [maxi(0, hp), hp_max], r.position + Vector2(r.size.x * 0.5, 1), Pic.WHITE, 8, 1, true)


# ------------------------------------------------------------------ hands
func _slot_under(p: Vector2) -> int:
	var P: Array = T.places(f.shape, f.ring.size())
	for i in P.size():
		if p.distance_to(P[i]) < T.REACH + 4:
			return i
	return -1


func _click_hand(i: int) -> void:
	if drag:
		return
	hold(i)


func _click_slot(i: int) -> void:
	if busy or over:
		return
	if held >= 0 and held != i or (held >= 0 and not closed()):
		drop(i)
	elif closed():
		hold(i)


func press(p: Vector2) -> void:
	if busy or over:
		return
	if not closed():
		for i in f.hand.size():
			if Rect2(T.hand_at(i, f.hand.size()) - Vector2(20, 20), Vector2(40, 40)).has_point(p):
				if held != i:
					hold(i)
					_from = p
					drag = held == i
					_skip_click = true
				return


var _from := Vector2.ZERO
var _skip_click := false


func click(p: Vector2) -> bool:
	if _skip_click:                # the press already picked it up
		_skip_click = false
		return true
	return super(p)


func release(p: Vector2) -> void:
	if drag and held >= 0 and p.distance_to(_from) > 8:
		var s := _slot_under(p)
		if s >= 0:
			_skip_click = true
			drop(s)
		else:
			held = -1
			g.play("down")
			fresh()
	drag = false


func moved() -> void:
	if held >= 0 and not g.by_keys:
		_try(_slot_under(g.mouse))


func key(k: int) -> bool:
	match k:
		KEY_SPACE:
			step()
			return true
		KEY_Z, KEY_BACKSPACE:
			if held >= 0:
				held = -1
				fresh()
			else:
				take_back()
			return true
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			if not closed():
				hold(k - KEY_1)
				if held >= 0:
					key_slot = f.where(1)
					_try(key_slot)
			elif held < 0:
				hold(k - KEY_1)
			elif k - KEY_1 < f.ring.size():
				drop(k - KEY_1)
			return true
		KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN:
			if held >= 0:
				var n: int = f.ring.size()
				key_slot = posmod((key_slot if key_slot >= 0 else f.flame) + (1 if k in [KEY_RIGHT, KEY_DOWN] else -1), n)
				_try(key_slot)
				g.play("tick")
				return true
		KEY_ENTER, KEY_KP_ENTER:
			if held >= 0 and key_slot >= 0:
				drop(key_slot)
				return true
		KEY_ESCAPE:
			if held >= 0:
				held = -1
				fresh()
				return true
	return false


# ------------------------------------------------------------------ the teacher
func _teach() -> void:
	hint = g.teacher.say(self)


func _draw_hint(on: CanvasItem) -> void:
	var lines := Pic.lines(hint["text"], 196)
	var size := Vector2(210, lines.size() * 11 + 10)
	var at: Vector2 = hint["at"]
	var box := Rect2((at - size * 0.5).floor(), size)
	box.position.x = clampf(box.position.x, 6, 634 - size.x)
	box.position.y = clampf(box.position.y, 6, 284 - size.y)
	Pic.panel(on, box, Color("2c1a0c"), Color("fbd666"), Color("6b4208"))
	for i in lines.size():
		Pic.say(on, lines[i], box.position + Vector2(7, 6 + i * 11), Pic.WHITE)
	if hint.has("to"):
		var to: Vector2 = hint["to"]
		var from := Vector2(clampf(to.x, box.position.x + 10, box.end.x - 10), box.end.y + 4 if to.y > box.end.y else box.position.y - 4)
		if to.y >= box.position.y and to.y <= box.end.y:            # it's right beside the box
			from = Vector2(box.end.x + 4 if to.x > box.end.x else box.position.x - 4, to.y)
			to.x -= signf(to.x - 320) * 22.0
		var d := (to - from).normalized()
		var far := from.distance_to(to) - 4 + sin(t * 8.0) * 3.0
		for i in range(0, int(far), 5):
			on.draw_rect(Rect2((from + d * i).floor() - Vector2(1, 1), Vector2(4, 4)), Pic.BLACK)
			on.draw_rect(Rect2((from + d * i).floor(), Vector2(2, 2)), Pic.GOLD.lightened(0.3))
		var tip_ := from + d * far
		for k in 5:
			var side := Vector2(-d.y, d.x) * (k * 1.2)
			on.draw_rect(Rect2((tip_ - d * k * 1.6 + side).floor(), Vector2(2, 2)), Pic.GOLD.lightened(0.3))
			on.draw_rect(Rect2((tip_ - d * k * 1.6 - side).floor(), Vector2(2, 2)), Pic.GOLD.lightened(0.3))
