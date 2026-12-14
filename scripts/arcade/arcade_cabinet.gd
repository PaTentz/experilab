class_name ArcadeCabinet
extends Node3D
## An arcade machine: a cabinet whose screen runs a whole game (THREE LEMONS first), betting
## your coins. Walk up, press E (interact): the screen grows until it fills yours and you play;
## the game's own way out (Esc; a pad's back button) shrinks it back onto the cabinet.
##   - its screen shows the game live when you're near (further off it keeps its last
##     picture and costs nothing);
##   - you bet your real coins (Wallet, through ArcadeWallet); nobody playing, it only looks;
##   - offline the world pauses while you play; online it goes on around you: you stand still
##     at the machine and nothing can hurt you (Player.at_machine);
##   - the music dips (Music.hushed); the machine's own sounds play on their own bus at the
##     game's sound volume, and you hear an unplayed machine only when you're close;
##   - no enemy appears near it (quiet_zones).
## A game fits a cabinet when it: takes `wallet` (set before it's added), says `closed` when
## you leave, keeps running while the world is paused, and is drawn for a 1280 x 720 screen.
## A new game is a new cabinet: setup(scene path, title, colour).

const CANVAS := Vector2i(1280, 720)   ## the size every cabinet game is drawn for (letterboxed to fit yours)

@export var live_distance := 9.0           ## the screen moves when you're within this many metres (inside the arcade, at its door); further, it keeps its last picture and costs nothing. More: alive from further off, but a running game costs ~2.5 ms a frame
@export_range(120, 720, 10) var idle_height := 360   ## how sharp the screen is on the cabinet, in pixels tall (more: crisper from up close, costs more; while you play it's always your screen's)
@export_range(0.0, 2.0, 0.05) var volume := 1.0       ## how loud the game is while you play it (on top of the game's sound volume)
@export_range(0.0, 1.0, 0.05) var idle_volume := 0.3  ## how loud a machine nobody plays is when you stand at it (it fades out by hear_distance)
@export var hear_distance := 8.0           ## you hear a machine nobody plays from this many metres away
@export_range(0.05, 1.5, 0.05) var zoom_time := 0.35  ## seconds the screen takes to grow and fill yours (and to shrink back)
@export var quiet_radius := 25.0           ## no enemy appears within this many metres of the machine

@export_group("Placed")   # (its own game: set per cabinet in the editor, not in the Lab)
@export_file("*.tscn") var game_path := ""   ## the game's scene (it plays on the screen)
@export var title := ""                      ## its name on the marquee and in the prompt ("three lemons")
@export var neon := Color(1.0, 0.85, 0.2)    ## the marquee's colour
@export_group("")

var playing := false                 ## you're at it (from the press to the end of the shrink back)
var game: Node                       ## the game on the screen (idle: one that only looks)
var wallet: ArcadeWallet             ## its money
var viewport: SubViewport            ## where the game draws (the cabinet's screen and, while you play, yours)

var _screen: MeshInstance3D
var _layer: CanvasLayer
var _shade: ColorRect
var _view: TextureRect
var _bus := ""
var _was_held := false
var _player: Player
var _zoom: Tween
var _entering := false   ## the screen is growing to fill yours (the game you play is built once it has)
var _broken := false   ## its game can't be loaded: out of order
var _leaving := false
var _started_ms := 0


func setup(scene_path: String, name_on_it: String, colour: Color) -> ArcadeCabinet:
	game_path = scene_path
	title = name_on_it
	neon = colour
	return self


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (the screen and the way back work while the world is paused)
	add_to_group("interactables")
	add_to_group("quiet_zones")
	add_to_group("arcade_cabinets")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	_bus = "Arcade%d" % get_instance_id()
	AudioServer.add_bus()
	var bi := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bi, _bus)
	AudioServer.set_bus_send(bi, "Master")
	get_tree().node_added.connect(_on_node_added)
	viewport = SubViewport.new()
	viewport.name = "Screen"
	viewport.disable_3d = true
	viewport.size_2d_override = CANVAS
	viewport.size_2d_override_stretch = true
	viewport.size = _idle_size()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	_build_body()
	_build_overlay()
	if game_path != "":   # (read on a thread while the level loads; the idle machine is built once it's in)
		ResourceLoader.load_threaded_request(game_path)


func _exit_tree() -> void:
	if playing and not _leaving:   # pulled away (a scene change online): the game settles and saves, you're let go
		if is_instance_valid(game) and not _entering:
			game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
		_let_go()
	var bi := AudioServer.get_bus_index(_bus)
	if bi > 0:
		AudioServer.remove_bus(bi)


# ---------------------------------------------------------------- interact

func interact_point() -> Vector3:
	return _screen.global_position


func interact_prompt() -> String:
	if _broken:
		return "out of order"
	return "play %s%s" % [title, "  (keyboard and mouse)" if Pad.using_pad else ""]


func interact(by: Node = null) -> void:
	if playing or game_path == "" or _broken:
		return
	var p := by as Player if by is Player else Players.local()
	if p == null or p != Players.local():
		return
	_player = p
	playing = true
	_entering = true
	_started_ms = Time.get_ticks_msec()
	_was_held = Net.is_paused()
	Net.set_paused(true)   # (offline the world pauses; online you wait at the machine)
	p.at_machine = true
	p.velocity = Vector3.ZERO
	Music.hushed(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Telemetry.log_event("arcade_start", {"game": title, "coins": Wallet.coins})
	var to := _full_rect()
	viewport.size = _pixels(to.size)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_layer.visible = true
	_zoom_between(_on_cabinet_rect(), to, 0.0, 1.0)
	await _zoom.finished
	if not is_inside_tree() or not playing:
		return
	# Now the screen fills yours and stands still: a fresh game on your real coins (it reads
	# them now). Building it takes a moment, unseen here.
	_load_game(false)
	_entering = false
	if game == null:   # (it couldn't be built after all: straight back out)
		_leaving = true
		_shrink_back()


## The game said it's done (you pressed Esc, or walked away from the broke screen).
func _on_closed() -> void:
	if not playing or _leaving or _entering:
		return
	_leaving = true
	game.process_mode = Node.PROCESS_MODE_DISABLED   # (it stops where it is: nothing spins on without you)
	Telemetry.log_event("arcade_end", {"game": title, "won": wallet.won, "lost": wallet.lost,
		"coins": Wallet.coins, "seconds": (Time.get_ticks_msec() - _started_ms) / 1000.0})
	_shrink_back.call_deferred()   # (not inside the game's own key handling)


## While the screen still fills yours: the idle machine back on it (the moment that takes is
## unseen); then it shrinks onto the cabinet and the world goes on.
func _shrink_back() -> void:
	_load_game(true)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_let_go()
	_zoom_between(_view.get_rect(), _on_cabinet_rect(), 1.0, 0.0)
	await _zoom.finished
	if not is_inside_tree():
		return
	_layer.visible = false
	playing = false
	_leaving = false
	viewport.size = _idle_size()


## Back to the world: unpaused (or no longer waiting), hurtable, music up, mouse to look.
func _let_go() -> void:
	Net.set_paused(_was_held)
	if is_instance_valid(_player):
		_player.at_machine = false
	Music.hushed(false)
	if not _was_held and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- the game on the screen

## A new copy of the game. look_only: the idle screen (sees your coins, never moves them,
## never saves); else the one you play.
func _load_game(look_only: bool) -> void:
	if is_instance_valid(game):
		viewport.remove_child(game)
		game.queue_free()
	game = null
	var scene := load(game_path) as PackedScene if game_path != "" else null
	if scene == null:
		_broken = true   # (no such game: a dark screen, not a retry every frame)
		push_warning("arcade: can't load %s" % game_path)
		return
	wallet = ArcadeWallet.new(look_only)
	game = scene.instantiate()
	game.set("wallet", wallet)
	var test_run := OS.get_cmdline_user_args().has("--lab-defaults")
	if test_run:
		Engine.set_meta("tl_nosave", true)   # (THREE LEMONS: a test run never reads or writes your real save)
	viewport.add_child(game)
	if Engine.has_meta("tl_nosave"):
		Engine.remove_meta("tl_nosave")
	if look_only and "save_path" in game:   # (the idle screen shows your progress, never writes it)
		game.set("save_path", "")
	if game.has_signal("closed"):
		game.connect("closed", _on_closed)
	if look_only:
		_idle_show.call_deferred()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if playing else SubViewport.UPDATE_ONCE   # (while you play it draws every frame; idle, _process decides)


## A machine nobody plays looks like a real one: nobody's coins in it (its "no money" notice
## hidden), playing by itself for passers-by (THREE LEMONS' attract mode), its glass looked at
## straight on.
func _idle_show() -> void:
	if not is_instance_valid(game) or wallet == null or not wallet.read_only:
		return
	var look := InputEventMouseMotion.new()   # (no movement: only where the "head" is)
	look.position = Vector2(viewport.size) * 0.5
	look.global_position = look.position
	viewport.push_input(look)
	var notice: Variant = game.get("_over")
	if notice is CanvasItem:
		(notice as CanvasItem).visible = false
	if game.has_method("_attract_start") and not bool(game.get("_attract")):
		game.call("_attract_start")


## Every sound the game makes goes through this machine's bus.
func _on_node_added(n: Node) -> void:
	if viewport != null and (n is AudioStreamPlayer) and viewport.is_ancestor_of(n):
		(n as AudioStreamPlayer).bus = _bus


func _process(_delta: float) -> void:
	if game == null and not playing and not _broken and game_path != "" \
			and ResourceLoader.load_threaded_get_status(game_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_load_game(true)
	var me := Players.local()
	var d := global_position.distance_to(me.global_position) if me != null else INF
	if playing:   # (one rule while you play: the screen draws every frame)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not playing and is_instance_valid(game):
		var near := d < live_distance
		game.process_mode = Node.PROCESS_MODE_ALWAYS if near else Node.PROCESS_MODE_DISABLED
		if near:
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		elif viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var loud := volume if playing else idle_volume * clampf(1.0 - d / maxf(hear_distance, 0.1), 0.0, 1.0)
	loud *= Sfx.volume if Sfx.enabled else 0.0
	var bi := AudioServer.get_bus_index(_bus)
	if bi > 0:
		AudioServer.set_bus_volume_db(bi, linear_to_db(maxf(loud, 0.0001)))
		AudioServer.set_bus_mute(bi, loud <= 0.0001)
	if playing and not _leaving and (_zoom == null or not _zoom.is_running()):
		_view.position = _full_rect().position   # (the window changed size: keep it filled)
		_view.size = _full_rect().size
		viewport.size = _pixels(_view.size)


## Everything you press goes to the game while you play (the pause menu, the Lab and the
## player don't see it). A pad's back button is the game's Esc.
func _input(event: InputEvent) -> void:
	if not playing:
		return
	get_viewport().set_input_as_handled()
	if _entering or _leaving or not is_instance_valid(game):
		return
	if event is InputEventJoypadButton:
		if event.is_action_pressed("ui_cancel"):
			for down: bool in [true, false]:
				var k := InputEventKey.new()
				k.keycode = KEY_ESCAPE
				k.physical_keycode = KEY_ESCAPE
				k.pressed = down
				viewport.push_input(k)
		return
	if event is InputEventJoypadMotion:
		return
	var ev := event
	if event is InputEventMouse:
		ev = event.duplicate()
		var r := _view.get_global_rect()
		var k := Vector2(viewport.size) / r.size
		var m := ev as InputEventMouse
		m.position = (m.position - r.position) * k
		m.global_position = m.position
		if ev is InputEventMouseMotion:
			(ev as InputEventMouseMotion).relative *= k
	viewport.push_input(ev)


# ---------------------------------------------------------------- the screen growing to fill yours

## Your screen, as big as the game fits (16:9, bars on the sides of a wider screen).
func _full_rect() -> Rect2:
	var full := get_viewport().get_visible_rect().size
	var s := minf(full.x / CANVAS.x, full.y / CANVAS.y)
	var sz := Vector2(CANVAS) * s
	return Rect2(((full - sz) * 0.5).round(), sz.round())


## Where the cabinet's screen is on yours right now (the zoom starts and ends there).
func _on_cabinet_rect() -> Rect2:
	var cam := get_viewport().get_camera_3d()
	var q := _screen.mesh as QuadMesh
	if cam != null and q != null:
		var pts: Array[Vector2] = []
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var w := _screen.global_transform * Vector3(c.x * q.size.x * 0.5, c.y * q.size.y * 0.5, 0.0)
			if cam.is_position_behind(w):
				pts.clear()
				break
			pts.append(cam.unproject_position(w))
		if not pts.is_empty():
			var r := Rect2(pts[0], Vector2.ZERO)
			for p: Vector2 in pts:
				r = r.expand(p)
			return r
	var mid := get_viewport().get_visible_rect().size * 0.5
	return Rect2(mid - Vector2(64, 36), Vector2(128, 72))


func _zoom_between(from: Rect2, to: Rect2, dark_from: float, dark_to: float) -> void:
	if _zoom != null:
		_zoom.kill()
	_view.position = from.position
	_view.size = from.size
	_shade.color.a = dark_from
	_zoom = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_zoom.tween_property(_view, "position", to.position, zoom_time)
	_zoom.tween_property(_view, "size", to.size, zoom_time)
	_zoom.tween_property(_shade, "color:a", dark_to, zoom_time)


## Screen pixels for a rect on the canvas (the window may be scaled from the canvas size).
func _pixels(sz: Vector2) -> Vector2i:
	var k := get_viewport().get_final_transform().get_scale()
	return Vector2i(maxi(int(sz.x * k.x), 64), maxi(int(sz.y * k.y), 36))


func _idle_size() -> Vector2i:
	return Vector2i(int(idle_height * CANVAS.x / float(CANVAS.y)), idle_height)


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 85   # over the HUD; under talk, the pause menu, the codex, the Lab and transitions
	_layer.visible = false
	add_child(_layer)
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_shade)
	_view = TextureRect.new()
	_view.texture = viewport.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_view)


# ---------------------------------------------------------------- the cabinet

## A lacquered cabinet facing +Z (turn the node to face the room): base, control deck with
## buttons, the screen tipped back a little, a lit marquee with the title, a lever on the right.
func _build_body() -> void:
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.42, 0.04, 0.09)
	body.roughness = 0.3
	body.metallic = 0.15
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.95, 0.74, 0.3)
	trim.metallic = 0.8
	trim.roughness = 0.3
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.03, 0.03, 0.04)
	black.roughness = 0.5
	var lit := StandardMaterial3D.new()
	lit.albedo_color = neon.darkened(0.5)
	lit.emission_enabled = true
	lit.emission = neon
	lit.emission_energy_multiplier = 0.6
	_box(Vector3(0.9, 0.95, 0.75), Vector3(0, 0.475, -0.05), body)              # base
	_box(Vector3(0.92, 0.06, 0.42), Vector3(0, 1.0, 0.2), black, -0.26)         # control deck, tipped to you
	_box(Vector3(0.9, 1.1, 0.6), Vector3(0, 1.55, -0.15), body)                 # the upper body
	_box(Vector3(0.84, 0.52, 0.03), Vector3(0, 1.5, 0.155), black, -0.17)        # the bezel (behind the glass, tipped back with it)
	_box(Vector3(0.94, 0.3, 0.62), Vector3(0, 2.24, -0.14), body)               # marquee box
	_box(Vector3(0.86, 0.22, 0.02), Vector3(0, 2.24, 0.175), lit)               # its lit panel
	for x: float in [-0.46, 0.46]:
		_box(Vector3(0.03, 2.38, 0.05), Vector3(x, 1.19, 0.17), trim)           # gold edges up the front
	_box(Vector3(0.94, 0.04, 0.05), Vector3(0, 0.96, 0.43), trim)               # and along the deck
	for i in 4:   # the deck's buttons
		var b := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.035
		c.bottom_radius = 0.035
		c.height = 0.03
		b.mesh = c
		var bm := StandardMaterial3D.new()
		bm.albedo_color = [Color(0.95, 0.2, 0.25), Color(0.95, 0.8, 0.2), Color(0.3, 0.85, 0.55), Color(0.95, 0.95, 0.9)][i]
		bm.emission_enabled = true
		bm.emission = bm.albedo_color
		bm.emission_energy_multiplier = 0.4
		b.material_override = bm
		b.position = Vector3(-0.27 + i * 0.18, 1.04, 0.22)
		b.rotation.x = -0.26
		add_child(b)
	var stick := _box(Vector3(0.04, 0.42, 0.04), Vector3(0.5, 1.28, 0.05), trim)  # the lever
	stick.rotation.x = 0.2
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	ball.mesh = sm
	var bl := StandardMaterial3D.new()
	bl.albedo_color = Color(1.0, 0.85, 0.15)
	bl.roughness = 0.25
	ball.material_override = bl
	ball.position = Vector3(0.5, 1.5, 0.09)
	add_child(ball)
	_screen = MeshInstance3D.new()
	_screen.name = "ScreenGlass"
	var q := QuadMesh.new()
	q.size = Vector2(0.78, 0.78 * CANVAS.y / CANVAS.x)
	_screen.mesh = q
	var sc := StandardMaterial3D.new()
	sc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sc.albedo_texture = viewport.get_texture()
	sc.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_screen.material_override = sc
	_screen.position = Vector3(0, 1.5, 0.18)
	_screen.rotation.x = -0.17
	add_child(_screen)
	var mq := Label3D.new()
	mq.text = title.to_upper()
	mq.font_size = 96
	mq.pixel_size = 0.0011
	mq.outline_size = 14
	mq.modulate = Color(1.0, 0.97, 0.85)
	mq.outline_modulate = neon.darkened(0.55)
	mq.position = Vector3(0, 2.24, 0.19)
	add_child(mq)
	var glow := OmniLight3D.new()   # the screen lights whoever stands at it
	glow.light_color = Color(0.75, 0.85, 1.0)
	glow.light_energy = 0.7
	glow.omni_range = 2.6
	glow.position = Vector3(0, 1.45, 0.7)
	add_child(glow)
	var solid := StaticBody3D.new()   # you bump into it (and the hook catches it)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.94, 2.4, 0.9)
	cs.shape = bx
	cs.position = Vector3(0, 1.2, 0.0)
	solid.add_child(cs)
	add_child(solid)


func _box(size: Vector3, at: Vector3, mat: Material, tilt := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	m.rotation.x = tilt
	add_child(m)
	return m


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Arcade"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
