extends Control
## RITUAL LOOP. You draw a ring of runes to summon a god. Monsters come instead.
## This file: the window, the 640x360 picture and the old monitor it's shown on, mouse and keys, sound calls, saving,
## what you've unlocked, and which screen is open. The rules are in rules/, the screens in screens/, all numbers in data/.

const Pic = preload("res://prototypes/ritual_loop/view/pic.gd")
const Fire = preload("res://prototypes/ritual_loop/view/fire.gd")
const Sound = preload("res://prototypes/ritual_loop/view/sound.gd")
const Teacher = preload("res://prototypes/ritual_loop/view/teacher.gd")
const NightRun = preload("res://prototypes/ritual_loop/rules/run.gd")
const Fight = preload("res://prototypes/ritual_loop/rules/fight.gd")
const R = preload("res://prototypes/ritual_loop/data/runes.gd")
const E = preload("res://prototypes/ritual_loop/data/enemies.gd")
const N = preload("res://prototypes/ritual_loop/data/nights.gd")
const S := "res://prototypes/ritual_loop/screens/"

const PLACES := ["THE CELLAR", "THE DROWNED CHAPEL", "NOWHERE"]
const W := 640
const H := 360
static var DIR := "user://ritual_loop/"          # tests use their own

## ON A MACHINE: another game (EXPERILAB's arcade cabinets) can run this one on a screen of its own. It sets `wallet` before adding
## this scene and connects `closed`. Then this game never touches the window, the mouse belongs to the host again when you leave,
## and QUIT says WALK AWAY. RITUAL LOOP has no money in it: the wallet only says that there is a host, and whether anybody is playing.
signal closed
var wallet: Object = null
var save_path := "on"                # "" = read and write nothing
var guest := false                   # on a machine
var only_show := false               # on a machine nobody plays: it plays by itself
var _attract := false
var _menu: Control                   # visible while the menu is open: a pad's second "back" then walks away (_to_menu)
var _left := false
var _hid_mouse := false


class Canvas extends Node2D:
	var g
	func _draw() -> void:
		g.paint(self)


var vp: SubViewport
var small_vp: SubViewport
var canvas: Canvas
var glass: ColorRect                 # the monitor
var k := 2.0                         # screen pixels per game pixel
var sound: Sound
var teacher: Teacher
var flame: Fire
var cold_flame: Fire

var screen = null                    # what's open
var over = null                      # what's open on top of it (menu, settings, manual)
var run = null                       # the night going on
var me := {}                         # everything that's kept: settings, unlocks, scores
var cheats := {}
var time := 0.0
var mouse := Vector2(320, 180)
var by_keys := false                 # you're using the arrow keys
var held_space := false
var space_t := 0.0
var _down := false
var _red := 0.0
var _white := 0.0
var _jolt := 0.0
var _jolt_t := 0.0
var _freeze := 0.0
var _note := ""
var _note_t := 0.0
var _typed := ""
var _wipe := 0.0                     # a new screen comes in with a melt
var _wipe_tex: ImageTexture
var _old_scale := []
var test_mode := false
var demo := false

const FRESH := {
	"v": 2, "set": {"sound": 8, "music": 6, "flash": true, "jolt": true, "speed": 1, "look": 1, "full": false},
	"nights": 0, "wins": 0, "packs": 0, "rings": ["circle"], "depth": {}, "won_with": [], "scores": [], "last_ring": [], "seen_runes": [], "seen_beasts": [],
	"taught": [], "circles": 0, "name": "AAA", "killed": 0, "omens": [], "last_setup": [0, 0],
}


# ------------------------------------------------------------------ start and stop
func _ready() -> void:
	guest = wallet != null
	only_show = guest and wallet.get("read_only") == true
	if only_show or Engine.has_meta("tl_nosave"):
		save_path = ""
	Pic.ready()
	load_me()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu = Control.new()
	_menu.visible = false
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	if not guest:
		var win := get_window()
		_old_scale = [win.content_scale_mode, win.content_scale_size, win.content_scale_aspect]
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	vp = SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.disable_3d = true
	add_child(vp)
	canvas = Canvas.new()
	canvas.g = self
	vp.add_child(canvas)
	small_vp = SubViewport.new()               # the same picture, tiny and soft: the glow
	small_vp.size = Vector2i(80, 45)
	small_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	small_vp.disable_3d = true
	add_child(small_vp)
	var mini_ := TextureRect.new()
	mini_.texture = vp.get_texture()
	mini_.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mini_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_.size = Vector2(80, 45)
	small_vp.add_child(mini_)
	glass = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://prototypes/ritual_loop/view/monitor.gdshader")
	m.set_shader_parameter("pic", vp.get_texture())
	m.set_shader_parameter("soft", small_vp.get_texture())
	glass.material = m
	add_child(glass)
	flame = Fire.new(44, 48, 1, 1.15)
	cold_flame = Fire.new(44, 48, 1, 1.15, true)
	sound = Sound.new()
	add_child(sound)
	teacher = Teacher.new(self)
	apply_settings()
	get_viewport().size_changed.connect(_fit)
	_fit()
	if not guest:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if screen == null:
		show_screen("title")


## The host gets its pointer back.
func _give_mouse_back() -> void:
	if _hid_mouse and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hid_mouse = false


func _exit_tree() -> void:
	_give_mouse_back()
	if not guest:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_window().content_scale_mode = _old_scale[0]
	if run != null and not demo:
		save_night()
	save_me()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_DISABLED, NOTIFICATION_ENABLED] and vp != null:          # switched off with its machine: it draws nothing either
		for v: SubViewport in [vp, small_vp]:
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if what == NOTIFICATION_ENABLED else SubViewport.UPDATE_DISABLED
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if run != null and not demo:
			save_night()
		save_me()


## The biggest whole number of screen pixels per game pixel, if that fills at least 90% of the window; else as big as fits.
func _fit() -> void:
	if glass == null or not is_inside_tree():
		return
	var room_ := get_viewport().get_visible_rect().size          # a machine's screen is laid out as 1280x720, however many pixels it really has
	var real := float(get_viewport().size.x) / maxf(1.0, room_.x) if guest else 1.0
	var s := room_ * real
	k = maxf(0.5, minf(s.x / W, s.y / H))
	if k >= 1.0 and floorf(k) / k > 0.9:
		k = floorf(k)
	glass.size = Vector2(W, H) * k / real
	glass.position = ((s - Vector2(W, H) * k) * 0.5).floor() / real
	glass.material.set_shader_parameter("k", k)


# ------------------------------------------------------------------ every frame
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_menu.visible = over != null and over.get_script().resource_path.ends_with("pause.gd")
	if guest and not only_show and not _left and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN          # the skull is the pointer
		_hid_mouse = true
	time += dt
	_note_t -= dt
	if held_space:
		space_t += dt
	if _freeze > 0.0:
		_freeze -= dt
	else:
		flame.tick(dt)
		cold_flame.tick(dt)
		if run != null and not demo and over == null:
			run.stats["seconds"] += dt
		(over if over != null else screen).tick(dt)
	_red = maxf(0.0, _red - dt * 3.4)
	_white = maxf(0.0, _white - dt * 6.0)
	_jolt_t += dt
	if _jolt_t > 0.035:
		_jolt_t = 0.0
		_jolt *= 0.72
		var on_: bool = me["set"]["jolt"] and _jolt > 0.6
		canvas.position = (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _jolt).round() if on_ else Vector2.ZERO
	_wipe = maxf(0.0, _wipe - dt * 1.9)
	glass.material.set_shader_parameter("red", _red if me["set"]["flash"] else _red * 0.25)
	glass.material.set_shader_parameter("white", _white if me["set"]["flash"] else 0.0)
	canvas.queue_redraw()


func paint(on: CanvasItem) -> void:
	if screen == null:
		return
	if over != null and over.covers:
		over.begin()
		over.draw(on)
	else:
		screen.begin()
		screen.draw(on)
		if over != null:
			on.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.62))
			over.begin()
			over.draw(on)
	_line(on)
	if _wipe > 0.0 and _wipe_tex != null:          # the old picture melts down, column by column
		for x in 80:
			var d := maxf(0.0, (1.0 - _wipe) * 620.0 - float((x * 7919) % 97) - 30.0 * sin(x * 0.35))
			on.draw_texture_rect_region(_wipe_tex, Rect2(x * 8, floorf(d), 8, H), Rect2(x * 8, 0, 8, H))
	if not by_keys and not only_show:
		Pic.pointer(on, mouse)


## The one line of text: whatever you point at, or what just happened.
func _line(on: CanvasItem) -> void:
	var top = over if over != null else screen
	var say: String = _note if _note_t > 0.0 else top.tip
	if say == "":
		return
	if top.has_method("line_at"):
		var r: Rect2 = top.line_at()
		Pic.para(on, say, r.position, int(r.size.x), Pic.WHITE if _note_t <= 0.0 else Pic.GOLD.lightened(0.35), 8, 1)
		return
	var lines := Pic.lines(say, 612)
	if lines.size() == 1:
		Pic.say(on, say, Vector2(320, 297), Pic.WHITE if _note_t <= 0.0 else Pic.GOLD.lightened(0.35), 8, 1)
	else:
		var h := lines.size() * 10 + 6
		Pic.panel(on, Rect2(10, 305 - h, 620, h))
		for i in lines.size():
			Pic.say(on, lines[i], Vector2(320, 309 - h + i * 10), Pic.WHITE if _note_t <= 0.0 else Pic.GOLD.lightened(0.35), 8, 1)


# ------------------------------------------------------------------ mouse and keys
func pointing(r: Rect2) -> bool:
	return not by_keys and r.has_point(mouse)


func _top():
	return over if over != null else screen


func _input(e: InputEvent) -> void:
	if screen == null or only_show:
		return
	if e is InputEventMouseMotion:
		mouse = _to_picture(e.position).clamp(Vector2.ZERO, Vector2(W - 1, H - 1))
		if e.relative.length() > 0.5:
			by_keys = false
		if _top().has_method("moved"):
			_top().moved()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = _to_picture(e.position).clamp(Vector2.ZERO, Vector2(W - 1, H - 1))
		by_keys = false
		if demo:
			if e.pressed:
				stop_demo()
			return
		if e.pressed:
			_down = true
			_top().press(mouse)
		elif _down:
			_down = false
			var top = _top()
			top.release(mouse)
			if top == _top():
				top.click(mouse)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		_top().key(KEY_ESCAPE if over != null else KEY_Z)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_top().key(KEY_PAGEUP if e.button_index == MOUSE_BUTTON_WHEEL_UP else KEY_PAGEDOWN)
	elif e is InputEventKey:
		get_viewport().set_input_as_handled()
		if e.keycode == KEY_SPACE:
			held_space = e.pressed
			if not e.pressed:
				space_t = 0.0
		if not e.pressed:
			return
		if demo:
			stop_demo()
			return
		if e.echo and e.keycode not in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN, KEY_BACKSPACE]:
			return
		if e.keycode == KEY_F10:
			next_look()
			return
		if e.keycode == KEY_ENTER and e.alt_pressed or e.keycode == KEY_F11:
			if not guest:
				me["set"]["full"] = not me["set"]["full"]
				apply_settings()
			return
		_key(e.keycode, e.unicode)


func _key(code: int, letter: int) -> void:
	var top = _top()
	if top.has_method("typed") and letter >= 32 and top.typed(char(letter)):
		return
	_cheat(letter)
	if top.key(code):
		return
	match code:
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_TAB:
			by_keys = true
			top.walk({KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP}.get(code, Vector2.DOWN))
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if by_keys:
				top.enter()
		KEY_ESCAPE:
			if over != null:
				close_over()
			elif run != null:
				pause()
			elif guest:
				quit_game()


# ------------------------------------------------------------------ screens
func show_screen(name_: String, arg = null) -> void:
	_melt()
	var script: Script = load(S + name_ + ".gd")
	over = null
	_note_t = 0.0
	screen = script.new(self) if arg == null else script.new(self, arg)
	screen.open()


func open_over(name_: String, arg = null) -> void:
	var script: Script = load(S + name_ + ".gd")
	var was = over
	over = script.new(self) if arg == null else script.new(self, arg)
	over.under = was
	over.open()


func close_over() -> void:
	play("down")
	over = over.under
	save_me()


func pause() -> void:
	open_over("pause")


func _melt() -> void:
	if screen == null or DisplayServer.get_name() == "headless":
		return
	var img := vp.get_texture().get_image()
	if img == null:
		return
	_wipe_tex = ImageTexture.create_from_image(img)
	_wipe = 1.0


## Opens whatever screen the night is at.
func go_on() -> void:
	if run == null:
		show_screen("title")
		return
	save_night()
	match run.state:
		"map":
			if run.layer < 0 and not run.told:
				run.told = true
				show_screen("episode")
			else:
				show_screen("map")
		"fight": show_screen("fight")
		"reward", "pick": show_screen("ring")
		"charm": show_screen("charm")
		"rest", "butcher", "event": show_screen("stop")
		"won", "lost": show_screen("end")


func fight_over() -> void:
	if demo:
		stop_demo()
		return
	var f = run.fight
	var won: bool = f.status() == 1
	if won:
		me["killed"] += 1
		if f.boss:
			me["circles"] = maxi(me["circles"], run.circle)
	run.end_fight()
	var fresh := unlock() if won else []
	if run.state in ["won", "lost"]:
		finish_night()
	save_me()
	if not fresh.is_empty():
		show_screen("news", fresh)
	elif won and f.boss and run.state != "won":
		show_screen("tally")
	else:
		go_on()


# ------------------------------------------------------------------ nights
func new_night(ring_i: int, depth: int, seed_ := 0, omen := "", endless := false) -> void:
	run = NightRun.new()
	run.first_night = me["nights"] == 0
	me["nights"] += 1
	me["last_setup"] = [ring_i, depth]
	if seed_ == 0:
		seed_ = 1 + randi() % 999999
	if run.first_night:
		omen = "quiet"
	run.begin(seed_, ring_i, depth, omen, pool(), me["last_ring"], endless)
	if run.omen not in me["omens"]:
		me["omens"].append(run.omen)
	cheats = {}
	save_me()
	go_on()


## The runes that can turn up: 30 at first, then packs of 6.
func pool() -> Array:
	var out: Array = R.FIRST.duplicate()
	var rest: Array = R.T.keys().filter(func(x): return x not in R.FIRST)
	out.append_array(rest.slice(0, me["packs"] * 6))
	return out


func finish_night() -> void:
	var won: bool = run.state == "won"
	if not won:
		me["last_ring"] = run.ring.duplicate()
	if won:
		me["wins"] += 1
		var key_: String = N.RINGS[run.ring_i]["key"]
		me["depth"][key_] = maxi(int(me["depth"].get(key_, 0)), mini(12, run.depth + 1))
		if key_ not in me["won_with"]:
			me["won_with"].append(key_)
	erase_night()


## What you've just earned: [[kind, what], ...]
func unlock() -> Array:
	if run.cheated:
		return []
	var out := []
	var packs := 0
	if me["circles"] >= 1:
		packs += 1
	if me["circles"] >= 2:
		packs += 1
	if me["killed"] >= 25 or run.state == "won":
		packs = maxi(packs, 3)
	while me["packs"] < packs:
		me["packs"] += 1
		out.append(["runes", me["packs"]])
	var won: bool = run.state == "won"
	var with := {}
	for x in me["won_with"]:
		with[x] = true
	if won:
		with[N.RINGS[run.ring_i]["key"]] = true
	var open := {"twins": me["circles"] >= 1, "pendulum": me["circles"] >= 2, "eight": not with.is_empty(), "wound": with.size() >= 2,
		"closed": won and run.depth >= 3 or me["depth"].values().any(func(x): return x >= 4)}
	for key_: String in open:
		if open[key_] and key_ not in me["rings"]:
			me["rings"].append(key_)
			out.append(["ring", key_])
	return out


# ------------------------------------------------------------------ saving
static func _write(name_: String, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + name_ + ".new", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	if FileAccess.file_exists(DIR + name_):
		DirAccess.remove_absolute(DIR + name_)
	DirAccess.rename_absolute(DIR + name_ + ".new", DIR + name_)


static func _read(name_: String) -> Dictionary:
	for n_ in [name_, name_ + ".new"]:
		if FileAccess.file_exists(DIR + n_):
			var j := JSON.new()
			if j.parse(FileAccess.get_file_as_string(DIR + n_)) == OK and j.data is Dictionary:
				return j.data
	return {}


func load_me() -> void:
	me = FRESH.duplicate(true)
	var d: Dictionary = NightRun._whole(_read("me.json")) if not Engine.has_meta("tl_nosave") else {}
	for key_: String in d:
		if me.has(key_) and typeof(me[key_]) == typeof(d[key_]):
			if key_ == "set":
				if d["set"].get("filter") == false:          # saves from before there were three screens
					me["set"]["look"] = 0
				for s: String in d["set"]:
					if me["set"].has(s) and typeof(me["set"][s]) == typeof(d["set"][s]):
						me["set"][s] = d["set"][s]
			else:
				me[key_] = d[key_]


func save_me() -> void:
	if save_path == "":
		return
	_write("me.json", me)


func save_night() -> void:
	if run == null or demo or run.state in ["won", "lost"] or save_path == "":
		return
	_write("night.json", run.save())


func erase_night() -> void:
	if save_path == "":
		return
	for n_ in ["night.json", "night.json.new"]:
		if FileAccess.file_exists(DIR + n_):
			DirAccess.remove_absolute(DIR + n_)


func has_night() -> bool:
	return save_path != "" and not _read("night.json").is_empty()


func load_night() -> bool:
	var d := _read("night.json")
	if d.is_empty():
		return false
	var r = NightRun.new()
	if not r.restore(d):
		erase_night()
		return false
	run = r
	if run.fight != null and run.fight.status() != 0:
		fight_over()
	else:
		go_on()
	return true


# ------------------------------------------------------------------ small services for the screens
func play(name_: String) -> void:
	if not demo or name_ not in ["click", "tick", "pick", "drop", "down", "no"]:
		sound.play(name_)


func rune_sound(r: int, chain: int) -> void:
	sound.rune(r, chain)


func music(name_: String) -> void:
	sound.music(name_)


func flash(red: float, white: float) -> void:
	_red = maxf(_red, red)
	_white = maxf(_white, white)


func jolt(n: float) -> void:
	_jolt = maxf(_jolt, n)


func freeze(s: float) -> void:
	if not test_mode:
		_freeze = maxf(_freeze, s)


func speed() -> float:
	return [0.7, 1.0, 1.6, 2.6][clampi(me["set"]["speed"], 0, 3)] * (4.0 if test_mode else 1.0)


func note(t: String) -> void:
	_note = t
	_note_t = 2.6


func see_rune(r: int) -> void:
	if r < R.CURSE and r & 63 not in me["seen_runes"] and not demo:
		me["seen_runes"].append(r & 63)


func see_beast(key_: String) -> void:
	if key_ not in me["seen_beasts"] and not demo:
		me["seen_beasts"].append(key_)


func did(what: String) -> void:
	teacher.did(what)


func apply_settings() -> void:
	var s: Dictionary = me["set"]
	sound.volume(s["sound"], s["music"])
	var m: ShaderMaterial = glass.material                    # which glass: 0 clean pixels, 1 old monitor, 2 arcade screen
	var want_: Shader = load("res://prototypes/ritual_loop/view/" + ("arcade" if s["look"] == 2 else "monitor") + ".gdshader")
	if m.shader != want_:
		m.shader = want_
		m.set_shader_parameter("pic", vp.get_texture())
		m.set_shader_parameter("soft", small_vp.get_texture())
		m.set_shader_parameter("k", k)
	m.set_shader_parameter("amount", 1.0 if s["look"] > 0 else 0.0)
	m.set_shader_parameter("curve", Vector2(BEND.x, BEND.y))
	m.set_shader_parameter("inset", BEND.z)
	m.set_shader_parameter("alive", 1.0 if s["flash"] else 0.0)
	if not test_mode and not guest:
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if s["full"] else DisplayServer.WINDOW_MODE_WINDOWED
		var now := DisplayServer.window_get_mode()
		if s["full"] != (now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN):
			DisplayServer.window_set_mode(want)


const BEND := Vector3(0.034, 0.055, 1.035)          # the arcade screen: how bent sideways, up and down, and how much smaller than the window
const LOOKS := ["CLEAN PIXELS", "OLD MONITOR", "ARCADE SCREEN"]

func next_look() -> void:
	me["set"]["look"] = (me["set"]["look"] + 1) % 3
	apply_settings()
	save_me()
	note("SCREEN: %s. F10 for the next one." % LOOKS[me["set"]["look"]])


## A point of the window as a point of the picture. The arcade screen is bent, so the pointer is too: the same sum as in arcade.gdshader.
func _to_picture(p: Vector2) -> Vector2:
	var uv := (p - glass.position) / glass.size
	if me["set"]["look"] == 2:
		var q := (uv * 2.0 - Vector2.ONE) * BEND.z
		q *= Vector2(1.0 + BEND.x * q.y * q.y, 1.0 + BEND.y * q.x * q.x)
		uv = q * 0.5 + Vector2(0.5, 0.5)
	return uv * Vector2(W, H)


func quit_game() -> void:
	save_me()
	if run != null:
		save_night()
	if guest:
		if not _left:
			_left = true
			sound.music("")
			_give_mouse_back()
			closed.emit()
		return
	if ResourceLoader.exists("res://prototypes/menu.tscn"):
		run = null
		get_tree().change_scene_to_file("res://prototypes/menu.tscn")
	else:
		get_tree().quit()


# ------------------------------------------------------------------ cheats: typed while you play
const CODES := {"ritbone": "bone", "ritskip": "skip", "ritrune": "rune", "righead": "bighead", "bighead": "bighead", "ritblood": "blood"}

func _cheat(letter: int) -> void:
	if run == null or letter < 97 or letter > 122:
		return
	_typed = (_typed + char(letter)).right(12)
	for c: String in CODES:
		if not _typed.ends_with(c):
			continue
		_typed = ""
		var what: String = CODES[c]
		if what != "bighead":
			run.cheated = true
		play("rite1")
		match what:
			"bone":
				cheats["bone"] = not cheats.get("bone", false)
				note("BONE SKIN %s. This night won't count." % ("ON" if cheats["bone"] else "OFF"))
			"bighead":
				if cheats.has("bighead"):
					cheats.erase("bighead")
				else:
					cheats["bighead"] = true
				note("BIGGER.")
			"skip":
				if run.state == "fight" and not screen.over:
					run.fight.e_hp = 0
					run.fight.e2_hp = 0
					screen._finish()
					note("GONE. This night won't count.")
			"rune":
				if run.state == "reward":
					run.offers = [1 + randi() % 48 | 64, 1 + randi() % 48 | 64, 1 + randi() % 48 | 64, 1 + randi() % 48 | 64, 1 + randi() % 48 | 64]
					run.takes = 3
					note("TAKE THREE. This night won't count.")
				else:
					note("That one works when you choose runes.")
			"blood":
				run.hp = run.hp_max
				if run.fight != null:
					run.fight.hp = run.fight.hp_max
					if screen.get("shown") != null:
						screen.shown.copy(run.fight)
						screen.fresh()
				note("FULL JAR. This night won't count.")
		break


# ------------------------------------------------------------------ the demo: leave the title alone and it plays itself
func start_demo() -> void:
	demo = true
	run = NightRun.new()
	var ring_i := randi() % 3
	run.begin(1 + randi() % 99999, ring_i, 0, "quiet", R.T.keys())
	run.circle = 1 + randi() % 3
	var all: Array = R.T.keys()
	for i in run.circle - 1:
		run.ring.append(1)
	for i in run.ring.size():
		if randi() % 3 > 0:
			run.ring[i] = all[randi() % all.size()] | (64 if randi() % 4 == 0 else 0)
	for i in run.hand.size():
		run.hand[i] = all[randi() % all.size()]
	var who: Array = E.CIRCLE[run.circle] + E.BOSSES[run.circle]
	run._start_fight(who[randi() % who.size()], -1)
	show_screen("demo")


func stop_demo() -> void:
	if only_show:                     # nobody's playing: the next one
		start_demo()
		return
	demo = false
	run = null
	show_screen("title")


# ------------------------------------------------------------------ what a machine asks for (see `wallet` at the top)
func _attract_start() -> void:
	_attract = true
	start_demo()


## A pad's "back" while the menu is open.
func _to_menu() -> void:
	quit_game()
