class_name Hud
extends Control
## Crosshair, hitmarker, dash charge pips, speed lines, speed readout, kill counter.
## Listens to the player's gun via signals.

@export var player: Player

@export_group("Indicators")
@export var show_speed := false           ## shows your speed as a number under the crosshair
@export var crosshair := true              ## shows a crosshair (off: nothing in the middle, but hit markers and the grapple dot still show)
@export var interact_prompt := true        ## shows a prompt like "e  enter molto" when something you can use is in reach
@export_enum("Bar (bottom right)", "Ring (round the crosshair)", "Both") var reload_style := 2   ## where the active-reload timing shows: a bar at the bottom right, a ring around the crosshair, or both
@export var reload_ring_radius := 36.0     ## how far the reload ring sits from the centre of the screen, in pixels
@export var weapon_crosshairs := true      ## each gun has its own crosshair that grows and shrinks with its real accuracy (off: one fixed cross)
@export var boss_arrow := true            ## an arrow at the screen edge points to the boss when it's off-screen (red while it's winding up an attack)
@export var threat_arrows := true         ## red arrows warn you about enemy shots coming at you from off-screen
@export var threat_time := 1.3            ## warn about shots that will reach you within this many seconds
@export var lava_warning := true          ## an orange band at the bottom of the screen when the floor under you is about to turn to lava, or you are in lava
@export var damage_markers := true         ## a red arc around the crosshair points toward whatever just hit you
@export var damage_marker_time := 1.2     ## how long the hit arc stays, in seconds
@export var damage_marker_radius := 92.0  ## how far from the crosshair the hit arc sits, in pixels
@export var damage_marker_width := 5.0    ## how thick the hit arc is, in pixels (big hits make it thicker)
@export var damage_marker_color := Color(1.0, 0.15, 0.2, 0.85)   ## the colour of the hit arc
@export var damage_marker_shadow := true  ## a dark edge behind the hit arc so it shows on bright floors
@export var kill_counter := true:   ## shows "popped: n" in the top-left once you've killed something
	set(v):
		kill_counter = v
		if kills_label != null:
			_update_kills()
@export var coin_counter := true:   ## shows your coins (gold) in the top-left, under the kill counter; it pops when you earn
	set(v):
		coin_counter = v
		if coins_label != null:
			_update_coins()

@export_group("Panel")
## Everything stays shown: nothing fades when it's not changing (the pause menu's "always
## show the HUD" does the same).
@export var always_show := false
## Parts that only show when they change (the weapon list, a full magazine, coins, kills)
## stay this many seconds, then fade.
@export var fade_after := 2.0
## Your health (left) and dash charges (right) as a thin ring round the crosshair, shown for
## a moment when they change; low health stays (the pause menu's "crosshair ring" too).
@export var crosshair_ring := true
## How far from the centre that ring sits, in pixels.
@export var ring_radius := 50.0
## How far apart the dash dots on the crosshair ring sit, in pixels.
@export var dash_dot_gap := 11.0
## How long (seconds) the ring stays after a change before it fades.
@export var ring_fade_after := 1.0
## A small ammo count shows by the crosshair once the magazine is down to this share (0.25 =
## a quarter). 0 = never.
@export_range(0.0, 1.0) var low_ammo_at := 0.25
## The screen edges darken a little while your health is low.
@export var low_health_edge := true
## "Low health" is under this share of your health (0.3 = 30%).
@export_range(0.0, 1.0) var low_health_at := 0.3
## How dark that edge gets (0 = not at all, 1 = very). More = harder to miss, but it hides
## more of the screen.
@export_range(0.0, 1.0) var low_health_strength := 0.3

@export_group("Speed lines")
@export var speed_lines := true   ## white streaks at the edges of the screen when you go fast; more and brighter the faster you go (falling and dives count too)
@export var speed_lines_from := 13.0   ## the speed (m/s) where the first faint streaks show (running is 9.5, a dash about 26)
@export var speed_lines_full := 40.0   ## the speed (m/s) where the streaks are at their thickest (40 = the sword's top-speed damage; lower = full streaks sooner)
@export_range(0.0, 2.0) var speed_lines_strength := 1.0   ## how bright the streaks are (0 = none, 2 = twice as bright)
@export var speed_lines_sword_colors := true   ## with the sword in hand the streaks take the blade's colour: orange once your speed doubles its damage, gold at top-speed damage (off: always white)

@onready var speed_label: Label = $SpeedLabel
@onready var kills_label: Label = $KillsLabel
@onready var help_label: Label = $HelpLabel

var _hit := 0.0
var _kill := false
var _crit := false
var _armored := false
var _kills := 0
var coins_label: Label   ## your coins (Wallet), under the kill counter
var _coin_pop: Tween
var _streaks: Array[Dictionary] = []
var _streak_intensity := 0.0
var _hurt := 0.0
var _parry := 0.0
var _perfect := 0.0
var _dodge := 0.0              ## perfect dodge flash
var _dmg_marks: Array[Dictionary] = []   ## { "dir": world direction toward the hit, "t": time left, "amount": damage }
var _changed := {}   ## what changed when (real seconds): "health", "dash", "ammo", "weapon", "coins", "kills"
var _seen := {}      ## their last values


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("hud")
	if player != null:
		player.hit_confirmed.connect(_on_hit_confirmed)   # (every hit of yours: guns, the sword, punches, projectiles)
		player.hurt.connect(_on_hurt)
		if player.healing != null:   # the ring's health side shows on a real heal (not the slow regen or rally)
			player.healing.healed.connect(func(_amount: float, why: String) -> void:
				if why != "regen" and why != "rally":
					_changed["ring_health"] = _now())
		player.melee.parried.connect(func(_count: int) -> void: _parry = 1.0)
		player.perfect_dodged.connect(func() -> void: _dodge = 1.0)
		player.gun.reloaded.connect(func(perfect: bool) -> void: _perfect = 1.0 if perfect else _perfect)
		if player.sword != null:   # a perfect guard bursts the same cyan ring as a parry
			player.sword.deflected.connect(func(_n: int, perfect: bool) -> void: _parry = 1.0 if perfect else _parry)
			player.sword.blocked.connect(func(perfect: bool) -> void: _parry = 1.0 if perfect else _parry)
	coins_label = Label.new()
	coins_label.name = "CoinsLabel"
	coins_label.add_theme_font_size_override("font_size", 17)
	coins_label.add_theme_color_override("font_color", Fx.COIN_GOLD)
	coins_label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.0))
	coins_label.add_theme_constant_override("outline_size", 4)
	coins_label.position = Vector2(24, 40)
	add_child(coins_label)
	_make_panel_layer()
	Wallet.changed.connect(_on_coins)
	_update_kills()
	_update_help()
	_update_coins()


## Controls line follows the current sprint setting (changeable live in the Dev Lab).
## H folds it to a one-word reminder (remembered, like Lab groups).
var _help_pad := false


func _update_help() -> void:
	if hints_folded():
		help_label.text = "H  show keys"
		help_label.modulate.a = 0.55
		_place_help(false)
		return
	help_label.modulate.a = 1.0
	var sprint_mode: bool = player != null and player.sprint_mode
	var move := "SHIFT sprint · V dash" if sprint_mode else "SHIFT dash"
	var held: WeaponDef = player.arsenal.def() if player != null else null   # (each weapon's own words: its file)
	var alt := _alt_word(held)
	var attack := "LMB %s%s%s" % [_fire_word(held), (" · RMB " + alt) if alt != "" else "",
		" · R reload" if player != null and player.gun.in_hand() and player.gun.has_magazine() else ""]
	_help_pad = Pad.using_pad
	if Pad.using_pad:   # a controller: its own buttons, read from the layout you play with
		var bf := Pad.button_for
		var throws: bool = player != null and player.items != null and player.items.current(Item.THROW) != null
		help_label.text = "%s jump · %s dash · %s slide/slam · %s %s · %s %s · %s hook · %s punch/parry%s · %s reload/use\n" % [
			bf.call("jump"), bf.call("dash"), bf.call("slide"), bf.call("fire"), _fire_word(held),
			bf.call("aim"), alt if alt != "" else "aim", bf.call("grapple"), bf.call("melee"),
			(" · %s throw" % bf.call("throw")) if throws else "", bf.call("pad_use")] \
			+ "%s last weapon (hold: wheel) · %s pause · %s mark · H hide this" % [bf.call("pad_swap"), bf.call("pad_pause"), bf.call("pad_mark")]
		help_label.add_theme_font_size_override("font_size", 11)
		help_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_place_help(true)
		return
	# F2 only shows while an A/B runs (it does nothing otherwise). X heal has its own hint by the health bar.
	var ab := " · F2 A/B" if Lab.ab_slot() != "" else ""
	# Two short lines (moves, then the rest) in a small font: one long line ran off the screen.
	help_label.text = "WASD move · SPACE jump · CTRL crouch/slide/slam · %s · %s · F punch/parry · Q hook · E use\n" % [move, attack] \
		+ "BKSP restart · ESC pause (codex there) · TAB scores (online) · F9 mark · F1 lab%s · ` console · H hide this" % ab
	help_label.add_theme_font_size_override("font_size", 11)
	help_label.grow_vertical = Control.GROW_DIRECTION_BEGIN   # the second line goes up, not off the bottom
	_place_help(true)


## Open: along the bottom, right of the panel (centred in what's left). Folded: the small reminder in the bottom-right corner
## (the bottom left is the panel).
func _place_help(open: bool) -> void:
	help_label.anchor_left = 0.0 if open else 1.0
	help_label.anchor_right = 1.0
	help_label.offset_left = (UiStyle.HUD_PANEL_RIGHT + 16.0) if open else -400.0
	help_label.offset_right = -16.0
	help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if open else HORIZONTAL_ALIGNMENT_RIGHT


func hints_folded() -> bool:
	return Lab.is_folded("HUD", "key hints")


func toggle_hints() -> void:
	Lab.set_folded("HUD", "key hints", not hints_folded())
	_update_help()


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_H:
		toggle_hints()


func _on_hit_confirmed(result: HitResult) -> void:
	_hit = 1.0
	_kill = result.killed
	_crit = result.crit
	_armored = result.armored
	if result.killed and not result.player:   # (a player taken out online isn't counted)
		_kills += 1
		_update_kills()


func _update_kills() -> void:
	kills_label.text = "kills: %d" % _kills
	kills_label.visible = kill_counter and _kills > 0   # only once something is popped (targets, blobs)


## Top-left: the kill counter; the coins under it.
func _place_kills() -> void:
	kills_label.position.y = 18.0
	coins_label.position.y = kills_label.position.y + (24.0 if kills_label.visible and kills_label.modulate.a > 0.0 else 0.0)   # (a faded-out kill counter leaves no gap)

var _speed_col := Color(0, 0, 0, 0)


func _update_coins() -> void:
	coins_label.text = "coins: %d" % Wallet.coins
	coins_label.visible = coin_counter and Wallet.coins > 0   # (from your first coin on)


## Earned: the counter updates and pops.
func _on_coins(_total: int, delta: int) -> void:
	_update_coins()
	if delta <= 0:
		return
	if _coin_pop != null:
		_coin_pop.kill()
	coins_label.pivot_offset = coins_label.size * Vector2(0.0, 0.5)
	coins_label.scale = Vector2.ONE * 1.3
	_coin_pop = create_tween()
	_coin_pop.tween_property(coins_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_clock += delta
	_place_kills()
	_track_changes()
	if _help_pad != Pad.using_pad and player != null:   # switched mouse <-> controller: its keys
		_update_help()
	_hit = maxf(_hit - delta * 5.0, 0.0)
	_hurt = maxf(_hurt - delta * 3.0, 0.0)
	_parry = maxf(_parry - delta * 2.5, 0.0)
	_dodge = maxf(_dodge - delta * 2.0, 0.0)
	_perfect = maxf(_perfect - delta * 1.2, 0.0)
	if not _dmg_marks.is_empty():
		for m: Dictionary in _dmg_marks:
			m["t"] = float(m["t"]) - delta
		_dmg_marks = _dmg_marks.filter(func(m: Dictionary) -> bool: return float(m["t"]) > 0.0)
	if player != null:
		if Engine.get_process_frames() % 30 == 0:
			_update_help()
		speed_label.visible = show_speed
		if show_speed:   # (only when shown, and only what changed: setting these re-lays the label)
			var spd := player.get_horizontal_speed()
			var st := "%d" % int(spd)
			if speed_label.text != st:
				speed_label.text = st
			var t := clampf((spd - player.run_speed) / 15.0, 0.0, 1.0)
			var col := Color.WHITE.lerp(Color(1.0, 0.45, 0.2), snappedf(t, 0.05))
			if col != _speed_col:
				_speed_col = col
				speed_label.add_theme_color_override("font_color", col)
	_update_streaks(delta)
	if player != null:
		var ps := _panel_state()
		if ps != _panel_was:   # (the panel: its own layer, drawn again only on a change)
			_panel_was = ps
			_panel_layer.queue_redraw()
	queue_redraw()


## How strong the speed lines are right now, 0..1: from speed_lines_from to
## speed_lines_full (eased, so a dash already shows plenty), and a burst on every dash.
func speed_amount() -> float:
	if player == null or not speed_lines:
		return 0.0
	var t := clampf((player.velocity.length() - speed_lines_from) / maxf(speed_lines_full - speed_lines_from, 0.1), 0.0, 1.0)
	return maxf(pow(t, 0.6), player.dash.flash)


## The streaks' colour: white, or with the sword in hand the blade's colour for the
## damage your speed gives right now (orange = double, gold = top).
func speed_lines_color() -> Color:
	if speed_lines_sword_colors and player != null and player.sword != null and player.sword.in_hand():
		var sw := player.sword
		return Color.WHITE.lerp(sw.hot_color, sw.heat()).lerp(sw.top_color, sw.top_heat())
	return Color.WHITE


## Speed-line streaks: each lives ~0.15 s, fades in/out and slides inward,
## so the effect flows instead of strobing every frame.
func _update_streaks(delta: float) -> void:
	var fxv := speed_amount()
	_streak_intensity = lerpf(_streak_intensity, fxv, 1.0 - exp(-12.0 * delta))
	for i in range(_streaks.size() - 1, -1, -1):
		var s := _streaks[i]
		s["life"] -= delta
		s["r0"] -= delta * 0.6
		if s["life"] <= 0.0:
			_streaks.remove_at(i)
	var wanted := int(6.0 + 30.0 * _streak_intensity) if _streak_intensity > 0.02 else 0
	while _streaks.size() < wanted:
		var max_life := randf_range(0.1, 0.22)
		_streaks.append({
			"ang": randf() * TAU,
			"r0": randf_range(0.55, 0.85),
			"life": max_life,
			"max": max_life,
			"w": randf_range(1.5, 4.0),
		})


## A diamond (square on its corner) around p; closed = repeat the first point (for outlines).
func _diamond(p: Vector2, r: float, closed := false) -> PackedVector2Array:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	if closed:
		pts.append(pts[0])
	return pts


func _draw() -> void:
	var c := size * 0.5
	var outline := Color(0.1, 0.05, 0.2, 0.8)
	if Pad.wheel_open and player != null:
		_draw_wheel(c, outline)
	elif player != null and player.loadout != null and player.loadout.radial_open:
		_draw_radial(c, outline)

	# Speed lines
	var edge := size.length() * 0.5
	var lines_col := speed_lines_color() if not _streaks.is_empty() else Color.WHITE
	for s: Dictionary in _streaks:
		var ang: float = s["ang"]
		var dirv := Vector2(cos(ang), sin(ang))
		var t: float = 1.0 - s["life"] / s["max"]
		lines_col.a = sin(t * PI) * 0.3 * _streak_intensity * speed_lines_strength
		draw_line(c + dirv * edge * float(s["r0"]), c + dirv * edge, lines_col, s["w"])

	# Hurt flash
	if _hurt > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.1, 0.2, 0.22 * _hurt))

	# Perfect dodge: a cyan frame round the screen and the word under the crosshair
	if _dodge > 0.0:
		var t := 28.0 * _dodge
		var col := Color(0.3, 0.95, 1.0, 0.45 * _dodge)
		draw_rect(Rect2(0.0, 0.0, size.x, t), col)
		draw_rect(Rect2(0.0, size.y - t, size.x, t), col)
		draw_rect(Rect2(0.0, t, t, size.y - t * 2.0), col)
		draw_rect(Rect2(size.x - t, t, t, size.y - t * 2.0), col)
		var font := get_theme_default_font()
		var word := "dodge"
		var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var at := c + Vector2(-ww * 0.5, 60.0 - _dodge * 10.0)
		draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(outline, _dodge))
		draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.4, 1.0, 1.0, _dodge))

	# Scope (a scoped gun fully aimed): dark all round a round window, the lens darkening at
	# its edge, a duplex reticle (thick outside, thin near the middle), a red dot, and faint
	# bullet-drop ticks under it.
	var scoped: bool = player != null and player.scoped()
	if scoped:
		_draw_scope(c)

	# Crosshair: each weapon's own style, sized from its live spread (stance, spray, aim),
	# so it grows when you run or jump and tightens when you stop, crouch or aim.
	if crosshair and not scoped and not (player != null and player.crawling):   # (crawling, down: nothing to aim; scoped: the reticle is the crosshair)
		var style := crosshair_style()
		var cone := spread_radius()
		if style == 1:   # circle: the cone itself, every pellet lands inside
			var white := Color(1, 1, 1, 0.9)
			draw_arc(c, cone, 0.0, TAU, 64, outline, 3.5)
			draw_arc(c, cone, 0.0, TAU, 64, white, 1.5)
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(c + d * (cone - 4.0), c + d * (cone + 7.0), outline, 4.0)
				draw_line(c + d * (cone - 4.0), c + d * (cone + 7.0), white, 2.0)
			UiStyle.dot(self, c, 3.0, outline)
			UiStyle.dot(self, c, 1.8, white)
		elif style == 3:   # sword: reach arcs that heat up with your speed
			_draw_sword_crosshair(c, outline)
		elif style == 2:   # dot: precise guns; a faint ring shows when the spread opens up
			UiStyle.dot(self, c, 3.5, outline)
			UiStyle.dot(self, c, 2.2, Color(1, 1, 1, 0.95))
			if cone > 6.0:
				draw_arc(c, cone, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 1.5)
		else:   # cross: the gap between the lines is the spread (2 px minimum, so the centre stays visible)
			var gap := maxf(2.0, cone) if style == 0 else 5.0
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(c + d * gap, c + d * (gap + 8.0), outline, 4.0)
				draw_line(c + d * gap, c + d * (gap + 8.0), Color(1, 1, 1, 0.95), 2.0)
		# Charge and bolt, the same on every style (a charge gun with a cross or circle too).
		var g: Gun = player.gun if player != null else null
		if g != null and g.charging:   # charge: a cyan arc fills clockwise from the top; full = a solid ring
			var rr := maxf(cone, 6.0) + (16.0 if style != 2 else 6.0)
			var cyan := Color(0.3, 0.95, 1.0)
			draw_arc(c, rr, -PI * 0.5, -PI * 0.5 + TAU * g.charge, 48, outline, 5.0)
			draw_arc(c, rr, -PI * 0.5, -PI * 0.5 + TAU * g.charge, 48, cyan if g.charge < 1.0 else Color.WHITE, 2.5)
		var bolt := g.bolt_progress() if g != null else -1.0
		if bolt >= 0.0:   # working the bolt: a thin arc fills clockwise; gone = ready to fire
			var br := 9.0 if style == 2 else maxf(cone, 6.0) + 10.0
			draw_arc(c, br, -PI * 0.5, -PI * 0.5 + TAU * bolt, 32, outline, 4.0)
			draw_arc(c, br, -PI * 0.5, -PI * 0.5 + TAU * bolt, 32, Color(1.0, 0.85, 0.6, 0.85), 1.8)

	# Interact prompt under the crosshair ("e  enter molto")
	if interact_prompt and not Talk.is_open and player != null and player.interactor != null:   # (mid-talk: the talk shows its own keys)
		var ptxt: String = player.interactor.prompt()
		if ptxt != "":
			var pfont := get_theme_default_font()
			var pw := pfont.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			var pat := c + Vector2(-pw * 0.5, 96.0)
			draw_string_outline(pfont, pat, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, outline)
			draw_string(pfont, pat, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.95))

	# Active reload as a ring round the crosshair (reload_style 1/2)
	if reload_style != 0 and player != null and player.gun.in_hand() and player.gun.has_magazine():
		_draw_reload_ring(c, outline)

	# Grapple: amber ring on the crosshair when something is in hook range
	if player != null and player.grapple != null and player.grapple.enabled and player.grapple.show_ring:
		var g: Grapple = player.grapple
		var amber := Color(1.0, 0.75, 0.25)
		if g.aim_hit and g.cooldown_left() <= 0.0:
			draw_arc(c, 19.0, 0.0, TAU, 32, outline, 4.0)
			draw_arc(c, 19.0, 0.0, TAU, 32, Color(amber, 0.9), 2.0)
		elif g.is_pulling():
			draw_arc(c, 19.0, 0.0, TAU, 32, Color(amber, 0.5), 2.0)

	# Grapple catch cue: an extremely faint amber speck where the hook would catch (catch_cue)
	if player != null and player.grapple != null and player.grapple.enabled and player.grapple.catch_cue:
		var gc: Grapple = player.grapple
		var cam3: Camera3D = player.camera
		if gc.aim_hit and gc.cooldown_left() <= 0.0 and not cam3.is_position_behind(gc.aim_point):
			UiStyle.dot(self, cam3.unproject_position(gc.aim_point), 1.6, Color(1.0, 0.8, 0.35, 0.4))

	# Guard meter: an arc under the crosshair while you guard or it fills back up (amber, then
	# red as it runs low; a broken guard flashes red).
	if player != null and player.sword != null and player.sword.in_hand():
		var sw: Sword = player.sword
		var left := sw.meter_left()
		if sw.guarding or left < 0.999 or sw.guard_broken_now():
			var span := deg_to_rad(110.0)
			var from := PI * 0.5 + span * 0.5   # (centred under the crosshair, filling from the left)
			var gc := Color(0.45, 0.9, 1.0).lerp(Color(1.0, 0.75, 0.3), clampf(1.0 - left / 0.6, 0.0, 1.0)).lerp(Color(1.0, 0.25, 0.2), clampf(1.0 - left / 0.3, 0.0, 1.0))
			var a := 0.9 if sw.guarding else 0.5
			draw_arc(c, 30.0, from, from - span, 32, Color(outline, 0.6), 6.0)
			if sw.guard_broken_now():
				draw_arc(c, 30.0, from, from - span, 32, Color(1.0, 0.2, 0.15, 0.5 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.02))), 3.5)
			elif left > 0.0:
				draw_arc(c, 30.0, from, from - span * left, 32, Color(gc, a), 3.5)

	# Parry: cyan ring bursting out of the crosshair
	if _parry > 0.0:
		var pr := 18.0 + (1.0 - _parry) * 40.0
		draw_arc(c, pr, 0.0, TAU, 48, Color(0.3, 0.95, 1.0, _parry), 3.0 + 3.0 * _parry)

	# Hitmarker: grey = bounced off armor, white = hit, orange = weak spot, big red = kill
	if _hit > 0.0:
		var hc := Color(1, 1, 1, _hit)
		var mark_len := 9.0
		var width := 3.0
		if _armored:
			hc = Color(0.6, 0.7, 0.8, _hit * 0.8)
			mark_len = 5.0
			width = 2.0
		if _crit:
			hc = Color(1.0, 0.55, 0.1, _hit)
			mark_len = 12.0
		if _kill:
			hc = Color(1.0, 0.15, 0.25, _hit)
			mark_len = 16.0
			width = 4.0
		var r := 10.0 + (1.0 - _hit) * 6.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(c + n * r, c + n * (r + mark_len), outline, width + 2.0)
			draw_line(c + n * r, c + n * (r + mark_len), hc, width)

	_draw_indicators()
	if player != null:
		var centre_free: bool = not scoped and not Pad.wheel_open and not (player.loadout != null and player.loadout.radial_open)   # (the scope and the wheels own the centre)
		if crosshair_ring_on() and centre_free and not player.crawling:
			_draw_crosshair_ring(c)
		if centre_free and not player.crawling:
			_draw_low_ammo(c)
		if low_health_edge:
			_draw_low_health()
		_draw_condition_edge()


## Controller weapon wheel (hold Triangle / Y, or L1): eight slots round the crosshair (up,
## then clockwise), the one under the right stick lit, the weapon in your hands marked. More
## than one page: dots under it, and which buttons flip them.
func _draw_wheel(c: Vector2, outline: Color) -> void:
	var font := get_theme_default_font()
	var radius := 104.0
	UiStyle.dot(self, c, radius + 44.0, Color(0.05, 0.02, 0.12, 0.5))
	draw_arc(c, radius + 44.0, 0.0, TAU, 64, Color(1, 1, 1, 0.12), 1.5)
	for i in Pad.SLOTS:
		var dir := Vector2(sin(TAU * i / Pad.SLOTS), -cos(TAU * i / Pad.SLOTS))
		var at := c + dir * radius
		var w: int = Pad.wheel_weapon(i)
		if w < 0:
			UiStyle.dot(self, at, 4.0, Color(1, 1, 1, 0.15))   # an empty slot
			continue
		var lit: bool = w == Pad.wheel_pick
		var held: bool = w == player.arsenal.weapon
		var label: String = Weapons.title_of(w)
		var fs := 20 if lit else 16
		var sw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if lit:
			UiStyle.dot(self, at, 38.0, Color(0.3, 0.95, 1.0, 0.25))
			draw_line(c + dir * 22.0, c + dir * (radius - 40.0), Color(0.3, 0.95, 1.0, 0.5), 2.0)
		var p := at + Vector2(-sw * 0.5, fs * 0.35)
		draw_string_outline(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, outline)
		draw_string(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.3, 0.95, 1.0) if lit else (UiStyle.GOLD if held else Color(1, 1, 1, 0.8)))
	var pages: int = Pad.wheel_pages()
	if pages > 1:
		for i in pages:
			UiStyle.dot(self, c + Vector2((float(i) - float(pages - 1) * 0.5) * 14.0, radius + 30.0), 4.0, UiStyle.GOLD if i == Pad.wheel_page else Color(1, 1, 1, 0.3))
		var hint := "%s / %s page" % Pad.page_buttons()
		var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(font, c + Vector2(-hw * 0.5, radius + 56.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, outline)
		draw_string(font, c + Vector2(-hw * 0.5, radius + 56.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.7))


## The mouse's weapon ring (hold B, Loadout.radial): what you carry round the crosshair from the
## top, clockwise, each with its key; the one the mouse points at lit, the one in your hands in
## gold, an empty slot a faint dot. A line from the centre shows where the mouse is pointing.
func _draw_radial(c: Vector2, outline: Color) -> void:
	var lo := player.loadout
	var font := get_theme_default_font()
	var ring := lo.radial_weapons()
	var n := ring.size()
	if n == 0:
		return
	var radius := 104.0 if n <= 6 else 124.0
	UiStyle.dot(self, c, radius + 44.0, Color(0.05, 0.02, 0.12, 0.5))
	draw_arc(c, radius + 44.0, 0.0, TAU, 64, Color(1, 1, 1, 0.12), 1.5)
	var lit_dir := Vector2.ZERO
	for i in n:
		var dir := Vector2(sin(TAU * i / n), -cos(TAU * i / n))
		var at := c + dir * radius
		var w: int = ring[i]
		var key := "%d" % (i + 1) if lo.carry == Loadout.Carry.LOADOUT else ("%d" % player.arsenal.key_of(w) if player.arsenal.key_of(w) > 0 else "")   # (past 9: no key)
		if w < 0:
			UiStyle.dot(self, at, 4.0, Color(1, 1, 1, 0.15))   # an empty slot
			UiStyle.hud_text(self, at + Vector2(-4.0, -12.0), key, 12, Color(1, 1, 1, 0.25), font)
			continue
		var lit: bool = w == lo.radial_pick
		var held: bool = w == player.arsenal.coming()
		var label: String = Weapons.title_of(w)
		var fs := 20 if lit else 16
		var sw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if lit:
			lit_dir = dir
			UiStyle.dot(self, at, 38.0, Color(0.3, 0.95, 1.0, 0.25))
		var p := at + Vector2(-sw * 0.5, fs * 0.35)
		draw_string_outline(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, outline)
		draw_string(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.3, 0.95, 1.0) if lit else (UiStyle.GOLD if held else Color(1, 1, 1, 0.8)))
		var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		UiStyle.hud_text(self, at + Vector2(-kw * 0.5, -fs * 0.9), key, 12, Color(1, 1, 1, 0.45), font)
	if lit_dir != Vector2.ZERO:
		draw_line(c + lit_dir * 22.0, c + lit_dir * (radius - 40.0), Color(0.3, 0.95, 1.0, 0.5), 2.0)
	var hint := "move the mouse to a weapon, let go of B"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	UiStyle.hud_text(self, c + Vector2(-hw * 0.5, radius + 70.0), hint, 13, Color(1, 1, 1, 0.6), font)


## Sword crosshair: a dot and two arcs (the cut) that open out and heat from white to the
## blade's hot colour as your speed climbs; combo pips under it; a bar across while
## guarding (bright in the perfect window); corner brackets on what a slash would lunge at.
func _draw_sword_crosshair(c: Vector2, outline: Color) -> void:
	var sw: Sword = player.sword
	if sw == null:
		return
	var heat := sw.heat()
	var col := sw.glow_color()
	var white := Color(1, 1, 1, 0.95)
	UiStyle.dot(self, c, 3.0, outline)
	UiStyle.dot(self, c, 1.8, white)
	var r := 13.0 + heat * 7.0 + sw.top_heat() * 4.0
	var w := 2.0 + heat * 1.5 + sw.top_heat()
	var span := deg_to_rad(38.0)
	var arc_col := white.lerp(col, 0.35 + heat * 0.65)
	for side: float in [0.0, PI]:
		draw_arc(c, r, side - span, side + span, 16, outline, w + 2.5)
		draw_arc(c, r, side - span, side + span, 16, arc_col, w)
	if sw.combo_hits > 1 and sw.since_swing < sw.swing_time * sw.finisher_time_mult + sw.combo_window:
		for i in sw.combo_hits:
			var p := c + Vector2((float(i) - float(sw.combo_hits - 1) * 0.5) * 9.0, r + 10.0)
			UiStyle.dot(self, p, 3.2, outline)
			UiStyle.dot(self, p, 2.0, col if i <= sw.step else Color(1, 1, 1, 0.25))
	if sw.guarding:
		var perfect := sw.guard_perfect()
		var gy := c.y - r - 8.0
		var gc := Color(0.6, 1.0, 1.0) if perfect else Color(1, 1, 1, 0.75)
		draw_line(Vector2(c.x - 26.0, gy), Vector2(c.x + 26.0, gy), outline, 6.5 if perfect else 4.5)
		draw_line(Vector2(c.x - 26.0, gy), Vector2(c.x + 26.0, gy), gc, 3.5 if perfect else 2.0)
	if sw.riposte_ready:
		var font := get_theme_default_font()
		var word := "riposte"
		var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var at := c + Vector2(-ww * 0.5, r + 34.0)
		draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, outline)
		draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 1.0, 1.0))
	var t: Node = sw.lunge_target
	if t != null and is_instance_valid(t) and not sw.swinging():
		var cam: Camera3D = player.camera
		var at3 := Combat.center(t)
		if not cam.is_position_behind(at3):
			var sp := cam.unproject_position(at3)
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var corner := sp + d * 18.0
				var pts := PackedVector2Array([corner - Vector2(d.x * 8.0, 0.0), corner, corner - Vector2(0.0, d.y * 8.0)])
				draw_polyline(pts, outline, 4.5)
				draw_polyline(pts, Color(col, 0.9), 2.0)


## Bottom right while the sword is out: the damage your speed gives right now ("x1.4"),
## a momentum bar (ticks = running and dash speed; past the second it turns gold), and the weapon list.
# ---------------------------------------------------------------- off-screen indicators

func _on_hurt(amount: float) -> void:
	_changed["ring_health"] = _now()
	_hurt = 1.0
	var dir: Vector3 = player.last_hurt_from
	if not damage_markers or dir == Vector3.ZERO:
		return
	for m: Dictionary in _dmg_marks:   # same direction again: refresh it, don't stack
		if (m["dir"] as Vector3).angle_to(dir) < deg_to_rad(20.0):
			m["dir"] = dir
			m["t"] = damage_marker_time
			m["amount"] = float(m["amount"]) + amount
			return
	_dmg_marks.append({"dir": dir, "t": damage_marker_time, "amount": amount})
	if _dmg_marks.size() > 6:
		_dmg_marks.pop_front()


## Screen angle of a world direction around the crosshair: 0 = straight ahead (up), + = to the right.
func marker_angle(dir: Vector3) -> float:
	var b := player.camera.global_basis
	var fwd := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var right := Vector3(b.x.x, 0.0, b.x.z).normalized()
	return atan2(dir.dot(right), dir.dot(fwd))


func _draw_damage_marks() -> void:
	var c := size * 0.5
	for m: Dictionary in _dmg_marks:
		var a := marker_angle(m["dir"])
		var fade := clampf(float(m["t"]) / damage_marker_time, 0.0, 1.0)
		var big := clampf(float(m["amount"]) / 30.0, 0.0, 1.0)   # bigger hits: wider, thicker arc
		var half := deg_to_rad(16.0 + 10.0 * big)
		var r := damage_marker_radius
		var w := damage_marker_width + 3.0 * big
		var mid := a - PI * 0.5   # screen angle: 0 = right, -PI/2 = up
		var col := damage_marker_color
		col.a *= fade
		if damage_marker_shadow:
			draw_arc(c, r, mid - half, mid + half, 24, Color(0, 0, 0, 0.5 * fade), w + 4.0, true)
		draw_arc(c, r, mid - half, mid + half, 24, col, w, true)
		var tip := c + Vector2(cos(mid), sin(mid)) * (r + 7.0 + w)   # small notch pointing out
		var side := Vector2(cos(mid + PI * 0.5), sin(mid + PI * 0.5)) * 6.0
		var base := c + Vector2(cos(mid), sin(mid)) * (r + 2.0)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), col)


func _draw_indicators() -> void:
	if player == null:
		return
	if damage_markers:
		_draw_damage_marks()
	var cam: Camera3D = player.camera
	var c := size * 0.5
	if boss_arrow:
		var run := get_tree().get_first_node_in_group("run") as Run
		var boss: Fighter = run.fight.main_fighter() if run != null and run.fight != null and is_instance_valid(run.fight) else null
		if boss != null and boss.visible and not boss.health.is_dead:
			var at := boss.global_position + Vector3.UP * 2.5
			var edge: Variant = _edge_point(cam, at, 54.0)
			if edge != null:
				var attacking := boss.move != null
				var col := Color(1.0, 0.25, 0.3) if attacking and fmod(Time.get_ticks_msec() / 1000.0 * 6.0, 1.0) < 0.6 else Color(0.75, 0.5, 1.0)
				if boss.posture != null and boss.posture.is_broken:
					col = Color(1.0, 0.85, 0.15)
				_arrow(edge[0], edge[1], 22.0, col)
				var label := "%s %dm" % [run.boss_label(), int(boss.global_position.distance_to(player.global_position))]
				var font := get_theme_default_font()
				var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				# Label under the arrow (above it on the bottom edge), kept on screen and clear of the threat chevrons.
				var dir: Vector2 = edge[1]
				var lp: Vector2 = (edge[0] as Vector2) - dir * 18.0 + Vector2(-w * 0.5, -26.0 if dir.y > 0.7 else 36.0)
				lp.x = clampf(lp.x, 8.0, size.x - w - 8.0)
				draw_string_outline(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
				draw_string(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	if threat_arrows:
		var me := player.global_position + Vector3.UP * 0.9
		var shown := 0
		for p in Projectile.hostile(get_tree()):
			if shown >= 8:
				break
			var pos := p.global_position
			var vel: Vector3 = p.velocity
			var to_me := me - pos
			var closing := vel.dot(to_me.normalized())
			if closing <= 0.5:
				continue
			var eta := to_me.length() / closing
			if eta > threat_time:
				continue
			# Only warn if it will actually pass close to you.
			var miss := (to_me - vel.normalized() * to_me.dot(vel.normalized())).length()
			if miss > 2.0:
				continue
			var edge: Variant = _edge_point(cam, pos, 90.0)
			if edge == null:
				continue
			var urgency := clampf(1.0 - eta / threat_time, 0.2, 1.0)
			_arrow(edge[0], edge[1], 12.0 + 8.0 * urgency, Color(1.0, 0.2, 0.25, 0.4 + 0.6 * urgency))
			shown += 1
	if lava_warning:
		_draw_lava_warning()


## Lava under you is heating up (1), or you're in lava (2): a hurting
## liquid in a level (anything in group "lava" with danger_under_player(); a Liquid says its
## kind's own warning, warning_text()).
func _draw_lava_warning() -> void:
	var danger := 0
	var words := "LAVA!"
	for lava: Node in get_tree().get_nodes_in_group("lava"):
		var d := int(lava.call("danger_under_player"))
		if d > danger and lava.has_method("warning_text"):
			words = str(lava.call("warning_text"))
		danger = maxi(danger, d)
	if danger == 0:
		return
	var blink := fmod(Time.get_ticks_msec() / 1000.0 * 6.0, 1.0) < 0.6
	var col := Color(1.0, 0.55, 0.1) if danger == 1 else Color(1.0, 0.2, 0.05)
	var h := 90.0
	for i in 6:   # soft gradient up from the bottom edge
		var a := (0.28 if blink else 0.16) * (1.0 - i / 6.0)
		draw_rect(Rect2(0.0, size.y - h * (i + 1) / 6.0, size.x, h / 6.0), Color(col, a))
	var text := "FLOOR HEATING — MOVE OR GET HIGH!" if danger == 1 else words
	if text == "":
		return
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var at := Vector2((size.x - w) * 0.5, size.y - 120.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col.lightened(0.3))


## Where to put an edge marker for a world point: [screen pos, direction], or null if it's on screen.
func _edge_point(cam: Camera3D, world: Vector3, inset: float) -> Variant:
	var c := size * 0.5
	# A point level with the lens (a boss landing right on you) can't be projected: nudge it
	# a hair in front so it reads as "to the side".
	var fwd := -cam.global_basis.z
	if absf((world - cam.global_position).dot(fwd)) < 0.01:
		world += fwd * 0.02
	var behind := cam.is_position_behind(world)
	var sp := cam.unproject_position(world)
	var inner := Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0)
	if not behind and inner.has_point(sp):
		return null
	var dir := sp - c
	if behind:
		dir = -dir
		if dir.length_squared() < 1.0:
			dir = Vector2.DOWN
	dir = dir.normalized()
	var half := c - Vector2(inset, inset)
	var t := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	return [c + dir * t, dir]


func _arrow(at: Vector2, dir: Vector2, s: float, col: Color) -> void:
	var side := Vector2(-dir.y, dir.x)
	var tip := at + dir * s
	var pts := PackedVector2Array([tip, at - dir * s * 0.4 + side * s * 0.8, at - dir * s * 0.4 - side * s * 0.8])
	draw_colored_polygon(pts, Color(0, 0, 0, 0.6 * col.a))
	var inner := PackedVector2Array([tip - dir * 3.0, at - dir * s * 0.2 + side * s * 0.6, at - dir * s * 0.2 - side * s * 0.6])
	draw_colored_polygon(inner, col)


## The crosshair style of the weapon in your hands (its file: WeaponDef.crosshair, or its gun
## stats'); -1 = the plain fixed cross (weapon crosshairs off).
func crosshair_style() -> int:
	if not weapon_crosshairs or player == null or player.arsenal == null:
		return -1
	var d := player.arsenal.def()
	var hs := player.arsenal.held_stats()
	return d.crosshair_style(hs) if d != null else (hs.crosshair if hs != null else 0)


## Its word for right mouse ("aim", "guard"); empty: right mouse does nothing with it (a gun that
## can't aim says nothing).
func _alt_word(d: WeaponDef) -> String:
	if d == null or player == null:
		return ""
	if player.launcher != null and player.launcher.on:   # (the Lab's test launcher has right mouse)
		return "test launcher"
	var hs := player.arsenal.held_stats()
	var a := d.action_on(WeaponAction.UseButton.SECOND)
	if a == null or (a.id == &"aim" and (hs == null or not hs.ads_enabled)):   # (a gun that can't aim says nothing)
		return ""
	return a.word


## Its word for left mouse ("shoot", "slash"; its file's action).
func _fire_word(d: WeaponDef) -> String:
	var w := d.word_on(WeaponAction.UseButton.PRIMARY) if d != null else ""
	return w if w != "" else "shoot"


## The scope's view (see where it's called).
func _draw_scope(c: Vector2) -> void:
	var r := size.y * 0.44
	var w := size.length()
	draw_arc(c, r + w * 0.5, 0.0, TAU, 96, Color(0.02, 0.02, 0.04, 0.97), w)
	for i in 14:   # the lens darkens toward its rim
		var t := float(i) / 14.0
		draw_arc(c, r - 2.0 - t * 28.0, 0.0, TAU, 128, Color(0.02, 0.02, 0.04, 0.16 * (1.0 - t) * (1.0 - t)), 2.6)
	draw_arc(c, r, 0.0, TAU, 128, Color(0.0, 0.0, 0.0, 0.9), 4.0)
	draw_arc(c, r - 2.5, 0.0, TAU, 128, Color(1.0, 0.9, 0.8, 0.18), 1.0)
	var ink := Color(0.03, 0.03, 0.05, 0.92)
	var gap := 7.0
	var thin := r * 0.34   # thin wires from the gap to here, then thick posts to the rim
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		draw_line(c + d * gap, c + d * thin, ink, 1.2)
		draw_line(c + d * thin, c + d * (r - 2.0), ink, 5.0 if d != Vector2.UP else 3.0)
	# Bullet drop: a tick under the dot for each distance in SCOPE_TICKS (put it on the target
	# at that range).
	for m: int in SCOPE_TICKS:
		var y := holdover_px(float(m))
		if y < 4.0 or y > thin:   # (closer than that it sits on the dot)
			continue
		draw_line(c + Vector2(-3.0, y), c + Vector2(3.0, y), ink, 1.0)
	UiStyle.dot(self, c, 2.6, Color(0, 0, 0, 0.8))
	UiStyle.dot(self, c, 1.7, Color(1.0, 0.22, 0.25))


## Distances (metres) the scope marks for bullet drop.
const SCOPE_TICKS := [200, 250, 300]


## Pixels under the dot where a target `dist` metres away must sit for a shot to land on it
## (the gun's bullet drop at that distance, at the zoom right now). 0: no drop there.
func holdover_px(dist: float) -> float:
	var hs: WeaponStats = player.arsenal.held_stats() if player != null else null
	if hs == null or dist <= 0.0:
		return 0.0
	var half_fov := deg_to_rad(player.camera.fov) * 0.5
	return hs.drop_at(dist) / dist / tan(half_fov) * size.y * 0.5


## Pixels from the centre to the edge of the live spread: every bullet lands inside.
## From the gun's real spread and the camera's real field of view, so stance, Lab
## spread, aiming and the Settings field of view all keep it honest. 0 = crosshairs off.
func spread_radius() -> float:
	if crosshair_style() < 0:
		return 0.0
	var h := player.held_handler()   # (the live spread of whoever works what you hold)
	var half_fov := deg_to_rad(player.camera.fov) * 0.5   # Camera3D fov is vertical
	return (h.current_spread() if h != null else 0.0) / tan(half_fov) * size.y * 0.5


# ---------------------------------------------------------------- reload ring

## Active reload round the crosshair: a thin track, the sweet spot as a glowing arc, and a
## bright dot sweeping clockwise from the top. Over the sweet spot it lights up; a jam
## turns it red; a perfect reload bursts an orange ring outwards.
func _draw_reload_ring(c: Vector2, outline: Color) -> void:
	var gun := player.gun
	var r := reload_ring_radius
	var top := -PI * 0.5
	if gun.reloading:
		var t := clampf(gun.reload_progress, 0.0, 1.0)
		var appear := clampf(t * 8.0, 0.0, 1.0)   # eases in over the first bit of the reload
		var ang := top + TAU * t
		var jam := gun.reload_jammed
		var head_col := Color(1.0, 0.3, 0.35) if jam else Color(1, 1, 1)
		# Track.
		draw_arc(c, r, 0.0, TAU, 72, Color(outline, 0.55 * appear), 5.0, true)
		draw_arc(c, r, 0.0, TAU, 72, Color(1.0, 0.3, 0.35, 0.5 * appear) if jam else Color(1, 1, 1, 0.14 * appear), 2.0, true)
		# Sweet spot: thick orange arc with rounded ends; bright while the dot is in it.
		if gun.stats.active_reload_enabled and not jam:
			var a0 := top + TAU * gun.stats.perfect_start
			var a1 := a0 + TAU * gun.stats.perfect_width
			var inside := t >= gun.stats.perfect_start and t <= gun.stats.perfect_start + gun.stats.perfect_width
			var alpha := (0.3 if gun.reload_tried else (1.0 if inside else 0.8)) * appear
			var zone_col := Color(1.0, 0.62, 0.2, alpha)
			var w := 7.0 if inside and not gun.reload_tried else 5.0
			draw_arc(c, r, a0, a1, 24, Color(outline, alpha), w + 3.0, true)
			draw_arc(c, r, a0, a1, 24, zone_col, w, true)
			for a: float in [a0, a1]:
				UiStyle.dot(self, c + Vector2(cos(a), sin(a)) * r, w * 0.5, zone_col)
		# Progress: a thin bright trail behind the dot.
		draw_arc(c, r, top, ang, 72, Color(head_col, 0.45 * appear), 2.0, true)
		var head := c + Vector2(cos(ang), sin(ang)) * r
		UiStyle.dot(self, head, 5.0, Color(outline, appear))
		UiStyle.dot(self, head, 3.5, Color(head_col, appear))
	elif _perfect > 0.0:
		var k := 1.0 - _perfect   # 0 -> 1 as it fades
		draw_arc(c, r + k * 26.0, 0.0, TAU, 72, Color(1.0, 0.62, 0.2, _perfect), 2.0 + 5.0 * _perfect, true)
		var word := "perfect"
		var font := get_theme_default_font()
		var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var at := c + Vector2(-ww * 0.5, -r - 14.0 - k * 10.0)
		draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(outline, _perfect))
		draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.7, 0.3, _perfect))


# ---------------------------------------------------------------- the panel (bottom left)

## Everything stays shown (always_show: the Lab's, with the pause menu's setting on top).
func always_on() -> bool:
	return always_show


## The crosshair ring is on (crosshair_ring: the Lab's, with the pause menu's setting on top).
func crosshair_ring_on() -> bool:
	return crosshair_ring


## The HUD's own clock: game time (it stops while paused, so pausing doesn't eat a fade).
func _now() -> float:
	return _clock


var _clock := 1000.0


## Notes what changed (for the parts that show on change), and fades the corner counters.
func _track_changes() -> void:
	if player == null:
		return
	var now := _now()
	var vals := {
		"health": snappedf(player.health, 0.5),
		"dash": snappedf(player.dash.charges, 0.25) if player.dash != null else 0.0,
		"ammo": player.gun.ammo,
		"weapon": player.arsenal.swap_to if player.arsenal.swapping else player.arsenal.weapon,
		"coins": Wallet.coins,
		"kills": _kills,
	}
	if _seen.has("dash") and float(vals["dash"]) < float(_seen["dash"]):   # a dash spent (not the refill)
		_changed["ring_dash"] = now
	for k: String in vals:
		if not _seen.has(k) or _seen[k] != vals[k]:
			if _seen.has(k):
				_changed[k] = now
			_seen[k] = vals[k]
	kills_label.modulate.a = shown("kills")
	coins_label.modulate.a = shown("coins")


## How visible a show-on-change part is now (1 = just changed or always on, fading to 0).
func shown(what: String, after := -1.0) -> float:
	if always_on():
		return 1.0
	var wait := fade_after if after < 0.0 else after
	var since := _now() - float(_changed.get(what, -100.0))
	return clampf(1.0 - (since - wait) / 0.5, 0.0, 1.0)


const PANEL_W := UiStyle.HUD_PANEL_W


## The panel is a layer of its own (under the rest of the HUD), drawn again only when what it
## shows changes: its backing and its dots cost ~0.2 ms a frame, drawn every frame
## (measured 2026-12-14). _panel_state() lists everything it shows: a new thing drawn in the
## panel must go into that list too, or it won't update.
var _panel_layer: Control
var _panel_was: Array = []
var _panel_ro := {}   ## the held handler's readout, this frame (worked out once, for the state and the drawing)
var _panel_wa := 0.0  ## how much the weapon part shows (0..1)


func _make_panel_layer() -> void:
	_panel_layer = Control.new()
	_panel_layer.name = "PanelLayer"
	_panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_layer.show_behind_parent = true   # (the screen-edge tints still go over it, as before)
	_panel_layer.draw.connect(func() -> void:
		if player != null and is_instance_valid(player):
			_draw_panel(_panel_layer, Color(0.1, 0.05, 0.2, 0.8)))
	add_child(_panel_layer)
	move_child(_panel_layer, 0)


## Everything the panel shows, as values: when this changes, the panel is drawn again.
func _panel_state() -> Array:
	var held := player.held_handler()
	_panel_ro = held.readout(player.arsenal.def(), self) if held != null else {}
	_panel_wa = 0.0 if held == null else (1.0 if _panel_ro.get("show", false) else maxf(shown("weapon"), shown("ammo") if _panel_ro.get("counts", false) else 0.0))   # (carrying nothing: no weapon part)
	var s: Array = [size, held, _panel_ro, _panel_wa, shown("weapon"), player.health, player.max_health]
	var heal := player.healing
	if heal != null:
		s.append_array([heal.rally_amount, heal.hard_damage, heal.hard])
	if player.dash != null:
		s.append_array([player.dash.max_charges(), player.dash.charges])
	if player.items != null:
		for it: Item in [player.items.current(Item.THROW), player.items.current(Item.USE)]:
			s.append(it)
			if it != null:
				s.append_array([it.charges, it.charges_max, it.in_use(), it.progress() if it.in_use() else 0.0, it.verb, it.none_left])
	var ar = player.arsenal
	s.append_array([ar.weapon, ar.swap_to, ar.swapping])
	if shown("weapon") > 0.0:   # (the weapon list over the panel: only while it shows; working out what you carry costs ~0.1 ms)
		s.append(ar.loadout())
		if player.loadout != null:
			s.append_array([player.loadout.carry, player.loadout.radial_weapons()])
	var c: Conditions = player.conditions
	if c != null:
		for d in c.shown():
			s.append_array([d, c.left_frac(d)])
	return s


## Bottom left, on a light backing: what you are and carry. The weapon (its name and ammo,
## or the sword's speed damage) on top, shown while it matters; your health; then one row of
## charges: dash (circles), a throwable (diamonds), the heal flask (pips). Drawn on `cv`, the
## panel's own layer.
func _draw_panel(cv: CanvasItem, outline: Color) -> void:
	var font := get_theme_default_font()
	var x0 := 16.0
	var bottom := size.y - 16.0
	# The weapon part: what the handler in your hands says (WeaponHandler.readout), on screen
	# while it asks (a magazine not full, the sword past standing still), else after a switch.
	var ro := _panel_ro
	var wa := _panel_wa
	var top := bottom - (86.0 if wa > 0.0 else 52.0)
	UiStyle.hud_panel(cv, Rect2(x0, top, PANEL_W, bottom - top))
	_draw_conditions(cv, font, x0, top - 6.0)
	if wa > 0.0:
		_draw_weapon_part(cv, font, Vector2(x0 + 12.0, bottom - 50.0), wa, ro)
	# Health.
	var bar := Rect2(Vector2(x0 + 12.0, bottom - 38.0), Vector2(PANEL_W - 80.0, 10.0))
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	cv.draw_rect(bar.grow(2.0), outline)
	cv.draw_rect(bar, Color(1, 1, 1, 0.08))
	var hp_col := UiStyle.health_color(frac)
	cv.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), hp_col)
	var heal := player.healing
	if heal != null and player.max_health > 0.0:
		var per := bar.size.x / player.max_health
		if heal.rally_amount > 0.0:   # rally: what hitting back can win back, lighter, right after your health
			cv.draw_rect(Rect2(bar.position.x + bar.size.x * frac, bar.position.y, heal.rally_amount * per, bar.size.y), Color(hp_col.lightened(0.5), 0.55))
		if heal.hard_damage and heal.hard > 0.0:   # hard damage: the closed-off end, dark with a line
			var hx := bar.end.x - heal.hard * per
			cv.draw_rect(Rect2(hx, bar.position.y, heal.hard * per, bar.size.y), Color(0.12, 0.02, 0.04, 0.9))
			cv.draw_line(Vector2(hx, bar.position.y - 2.0), Vector2(hx, bar.end.y + 2.0), UiStyle.DANGER, 2.0)
	UiStyle.hud_text(cv, Vector2(bar.end.x + 10.0, bar.end.y + 1.0), "%d" % ceili(player.health), UiStyle.HUD_MID, hp_col, font)
	# Charges: dash, then the throwable, then the drink.
	var y := bottom - 13.0
	var x := x0 + 18.0
	if player.dash != null:
		var dmax: int = player.dash.max_charges()
		for i in dmax:
			var p := Vector2(x, y)
			var fill := clampf(player.dash.charges - float(i), 0.0, 1.0)
			UiStyle.dot(cv, p, 7.5, outline)
			cv.draw_arc(p, 5.0, 0.0, TAU, 20, Color(UiStyle.MOVE, 0.25), 1.5)
			if fill >= 1.0:
				UiStyle.dot(cv, p, 5.5, UiStyle.MOVE)
			elif fill > 0.0:
				cv.draw_arc(p, 4.5, -PI * 0.5, -PI * 0.5 + TAU * fill, 20, Color(UiStyle.MOVE, 0.8), 2.5)
			x += 19.0
	var belt: Item = player.items.current(Item.THROW) if player.items != null else null
	if belt != null:
		x += 10.0
		for i in belt.charges_max:
			var p := Vector2(x, y)
			var fill := clampf(belt.charges - float(i), 0.0, 1.0)
			cv.draw_colored_polygon(_diamond(p, 8.5), outline)
			cv.draw_polyline(_diamond(p, 6.0, true), Color(belt.color, 0.3), 1.5)
			if fill >= 1.0:
				cv.draw_colored_polygon(_diamond(p, 6.5), belt.color)
			elif fill > 0.15:
				cv.draw_colored_polygon(_diamond(p, 6.0 * fill), Color(belt.color, 0.55))
			x += 19.0
	var drink: Item = player.items.current(Item.USE) if player.items != null else null
	if drink != null:
		x += 10.0
		var left := int(drink.charges)
		for i in drink.charges_max:
			var p := Vector2(x, y)
			cv.draw_rect(Rect2(p - Vector2(5, 7), Vector2(10, 14)).grow(2.0), outline)
			if i < left:
				cv.draw_rect(Rect2(p - Vector2(5, 7), Vector2(10, 14)), drink.color)
			elif i == left and drink.in_use():
				var h := 14.0 * drink.progress()
				cv.draw_rect(Rect2(p + Vector2(-5, 7 - h), Vector2(10, h)), drink.color)
			else:
				cv.draw_rect(Rect2(p - Vector2(5, 7), Vector2(10, 14)), Color(1, 1, 1, 0.12))
			x += 16.0
		var hint := ("X " + drink.verb) if left > 0 else drink.none_left
		UiStyle.hud_text(cv, Vector2(x + 2.0, y + 5.0), hint, UiStyle.HUD_SMALL, UiStyle.HUD_DIM, font)
	# The weapon list, over the panel, when you switch.
	var la := shown("weapon")
	if la > 0.0:
		_draw_loadout(cv, font, Vector2(x0 + 4.0, top - 10.0), la)


## The top of the panel: the weapon's name, then what its handler reports (WeaponHandler.readout):
## a big number on the right (a gun's ammo and magazine, the sword's speed damage "x1.4"), a
## thin bar under them (the reload with its gold zone, the sword's momentum with its ticks), a
## line in place of the name (reloading) or a word after it ("perfect"). The same for any weapon.
func _draw_weapon_part(cv: CanvasItem, font: Font, at: Vector2, a: float, ro: Dictionary) -> void:
	var gun := player.gun
	var right := at.x + PANEL_W - 24.0
	var title := Weapons.title_of(gun.player.arsenal.swap_to if gun.player.arsenal.swapping else gun.player.arsenal.weapon)
	if ro.has("label"):   # (it takes the name's place)
		var lc: Color = ro.get("label_color", UiStyle.HUD_DIM)
		UiStyle.hud_text(cv, at, String(ro.label), UiStyle.HUD_SMALL, Color(lc, lc.a * a), font)
	else:
		UiStyle.hud_text(cv, at, title, UiStyle.HUD_SMALL, Color(UiStyle.HUD_DIM, UiStyle.HUD_DIM.a * a), font)
	if ro.has("big"):
		var n := String(ro.big)
		var sub := String(ro.get("sub", ""))
		var ws := UiStyle.hud_text_w(sub, UiStyle.HUD_SMALL, font) if sub != "" else 0.0
		var wn := UiStyle.hud_text_w(n, UiStyle.HUD_BIG, font)
		var bc: Color = ro.get("big_color", UiStyle.INFO)
		UiStyle.hud_text(cv, Vector2(right - ws - wn, at.y + 2.0), n, UiStyle.HUD_BIG, Color(bc, bc.a * a), font)
		if sub != "":
			UiStyle.hud_text(cv, Vector2(right - ws, at.y + 2.0), sub, UiStyle.HUD_SMALL, Color(UiStyle.HUD_DIM, UiStyle.HUD_DIM.a * a), font)
	if ro.has("bar"):
		var bar := Rect2(Vector2(at.x, at.y + 5.0), Vector2(PANEL_W - 24.0, 4.0))
		cv.draw_rect(bar, Color(1, 1, 1, 0.1 * a))
		if ro.has("zone"):
			var z: Vector2 = ro.zone
			var zc: Color = ro.get("zone_color", UiStyle.REWARD)
			cv.draw_rect(Rect2(bar.position + Vector2(bar.size.x * z.x, 0.0), Vector2(bar.size.x * z.y, bar.size.y)), Color(zc, zc.a * a))
		var f := float(ro.bar)
		if f > 0.0:
			var fc: Color = ro.get("bar_color", UiStyle.INFO)
			cv.draw_rect(Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)), Color(fc, fc.a * a))
		for t: float in ro.get("ticks", []):
			var x := bar.position.x + bar.size.x * t
			cv.draw_line(Vector2(x, bar.position.y - 2.0), Vector2(x, bar.end.y + 2.0), Color(1, 1, 1, 0.6 * a), 2.0)
		if ro.has("marker"):
			var mx := bar.position.x + bar.size.x * float(ro.marker)
			var mc: Color = ro.get("marker_color", UiStyle.INFO)
			cv.draw_line(Vector2(mx, bar.position.y - 4.0), Vector2(mx, bar.end.y + 4.0), Color(UiStyle.HUD_OUTLINE, UiStyle.HUD_OUTLINE.a * a), 4.0)
			cv.draw_line(Vector2(mx, bar.position.y - 4.0), Vector2(mx, bar.end.y + 4.0), Color(mc, mc.a * a), 2.0)
	if ro.has("note") and not ro.has("label"):
		var tw := UiStyle.hud_text_w(title, UiStyle.HUD_SMALL, font)
		var nc: Color = ro.get("note_color", UiStyle.REWARD)
		UiStyle.hud_text(cv, Vector2(at.x + tw + 12.0, at.y), String(ro.note), UiStyle.HUD_SMALL, Color(nc, nc.a * a), font)


## "1 sword   2 assault rifle   3 shotgun   4 sniper" (what you carry, by their keys) over the
## panel when you switch, the one in your hands lit. A loadout shows every slot, an empty one as "2 -".
func _draw_loadout(cv: CanvasItem, font: Font, at: Vector2, a: float) -> void:
	var gun := player.gun
	var owned: Array[int] = gun.player.arsenal.loadout()
	var lo := player.loadout
	var row: Array[int] = owned
	if lo != null and lo.carry == Loadout.Carry.LOADOUT:
		row = lo.radial_weapons()   # (every slot, empty ones too)
	if row.size() <= 1:
		return
	var labels: Array[String] = []
	var total := 0.0
	for n in row.size():
		var i := row[n]
		var kn: int = n + 1 if lo != null and lo.carry == Loadout.Carry.LOADOUT else gun.player.arsenal.key_of(i)
		labels.append(("%d " % kn if kn > 0 else "") + (Weapons.title_of(i) if i >= 0 else "-"))   # (past 9: no key, just its name)
		total += UiStyle.hud_text_w(labels[-1], UiStyle.HUD_SMALL, font) + 10.0
	var px := UiStyle.HUD_SMALL if total <= PANEL_W else UiStyle.HUD_SMALL - 2   # (stays over the panel, clear of the boss bar)
	var x := at.x
	for n in row.size():
		var i := row[n]
		var label := labels[n]
		var held: bool = i >= 0 and i == gun.player.arsenal.coming()
		UiStyle.hud_text(cv, Vector2(x, at.y), label, px, Color(UiStyle.INFO if held else UiStyle.HUD_DIM, (1.0 if held else 0.5) * a), font)
		x += UiStyle.hud_text_w(label, px, font) + 10.0


# ---------------------------------------------------------------- round the crosshair

## Your health as an arc on the crosshair's left (filling from the bottom) and your dash
## charges as dots on its right. Each side shows on its own for a moment when it changes
## (a dash shows the dots, a hit or a real heal the arc; the slow regen and dash refills
## don't bring them back); low health keeps the arc.
func _draw_crosshair_ring(c: Vector2) -> void:
	var now := _now()
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	var low := frac <= low_health_at
	var side := ring_alphas()
	var a := side.x
	var r := ring_r()
	var span := 1.3   # radians each side covers
	var start := PI + span * 0.5   # lower left, filling upward
	if a > 0.0:
		_draw_health_arc(c, r, span, start, frac, low, now, a)
	if player.dash == null:
		return
	var dmax: int = player.dash.max_charges()
	var da := side.y
	if da <= 0.0:
		return
	for i in dmax:
		var ang := (float(dmax - 1) * 0.5 - float(i)) * dash_dot_gap / r   # side by side round the right, centred; the first charge lowest (fills bottom up, like the health arc)
		var p := c + Vector2(cos(ang), sin(ang)) * r
		var fill := clampf(player.dash.charges - float(i), 0.0, 1.0)
		UiStyle.dot(self, p, 4.5, Color(0, 0, 0, 0.5 * da))
		UiStyle.dot(self, p, 3.0, Color(UiStyle.MOVE, (0.95 if fill >= 1.0 else 0.15 + 0.4 * fill) * da))




## The crosshair ring's radius: ring_radius, pushed out past the weapon's spread circle when
## that grows big (the sniper from the hip), so the two never sit on each other.
func ring_r() -> float:
	var r := ring_radius
	if crosshair and crosshair_style() in [1, 2]:
		r = maxf(r, spread_radius() + (19.0 if crosshair_style() == 1 else 12.0))   # (the circle's ticks reach 7 px out)
	return r

## How visible each side of the crosshair ring is now: x = health (left), y = dash (right).
## Each fades on its own after its own change; low health keeps the health side.
func ring_alphas() -> Vector2:
	if player != null and player.health <= 0.0:
		return Vector2.ZERO   # (dead: nothing round the crosshair)
	if always_on():
		return Vector2.ONE
	var a := shown("ring_health", ring_fade_after)
	if player != null and player.max_health > 0.0 and player.health / player.max_health <= low_health_at:
		a = maxf(a, 0.85)
	return Vector2(a, shown("ring_dash", ring_fade_after))


func _draw_health_arc(c: Vector2, r: float, span: float, start: float, frac: float, low: bool, now: float, a: float) -> void:
	draw_arc(c, r, start, start - span, 24, Color(0, 0, 0, 0.45 * a), 5.0)
	draw_arc(c, r, start, start - span, 24, Color(1, 1, 1, 0.12 * a), 2.5)
	if frac > 0.0:
		var col := UiStyle.health_color(frac)
		if low:
			col.a = 0.7 + 0.3 * sin(now * TAU * 1.5)
		draw_arc(c, r, start, start - span * frac, 24, Color(col, col.a * a), 2.5)

## A small ammo count by the crosshair once the magazine runs low (not while reloading: the
## reload ring is there then).
func _draw_low_ammo(c: Vector2) -> void:
	var gun := player.gun
	if low_ammo_at <= 0.0 or not gun.in_hand() or not gun.has_magazine() or gun.reloading:
		return
	if float(gun.ammo) > float(gun.stats.magazine_size) * low_ammo_at:
		return
	var col := UiStyle.DANGER if gun.ammo <= maxi(gun.stats.magazine_size / 10, 1) else UiStyle.USE
	var t := "%d" % gun.ammo if gun.ammo > 0 else "reload"
	UiStyle.hud_text(self, c + Vector2(ring_r() * 0.55, ring_r() * 0.95), t, UiStyle.HUD_SMALL, col, get_theme_default_font())


## Low health: the screen's edges darken a little, slowly breathing (not a red screen).
func _draw_low_health() -> void:
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	if frac > low_health_at or player.health <= 0.0:
		return
	var k := (0.4 + 0.6 * (1.0 - frac / maxf(low_health_at, 0.01))) * (0.75 + 0.25 * sin(_now() * TAU * 0.8))
	var w := minf(size.x, size.y) * 0.16
	for i in 6:
		var a := low_health_strength * k * (1.0 - i / 6.0)
		var d := w * i / 6.0
		var col := Color(0.25, 0.0, 0.03, a)
		draw_rect(Rect2(0.0, d, size.x, w / 6.0), col)
		draw_rect(Rect2(0.0, size.y - d - w / 6.0, size.x, w / 6.0), col)
		draw_rect(Rect2(d, 0.0, w / 6.0, size.y), col)
		draw_rect(Rect2(size.x - d - w / 6.0, 0.0, w / 6.0, size.y), col)


## Your conditions (docs/conditions.md), just above the panel: a small box each (the strongest
## first), its colour, its name, and a line under it for the time it has left.
func _draw_conditions(cv: CanvasItem, font: Font, x0: float, bottom: float) -> void:
	var c: Conditions = player.conditions
	if c == null or c.active.is_empty():
		return
	var x := x0
	var h := 22.0
	var n := 0
	for d in c.shown():
		if n >= 4:
			break
		n += 1
		var label := d.label().to_upper()
		var w := UiStyle.hud_text_w(label, UiStyle.HUD_SMALL, font) + 30.0
		var r := Rect2(x, bottom - h, w, h)
		UiStyle.hud_panel(cv, r)
		UiStyle.dot(cv, Vector2(r.position.x + 10.0, r.position.y + h * 0.5 - 1.0), 4.5, d.color)
		UiStyle.hud_text(cv, Vector2(r.position.x + 20.0, r.position.y + h * 0.5 + 4.0), label, UiStyle.HUD_SMALL, d.color.lightened(0.35), font)
		cv.draw_rect(Rect2(r.position.x + 4.0, r.end.y - 3.0, (w - 8.0) * c.left_frac(d), 2.0), Color(d.color, 0.9))
		x += w + 6.0


## The screen edges take the colour of your strongest condition (burning: orange, frozen: ice),
## gently pulsing, like the low-health edge.
func _draw_condition_edge() -> void:
	var c: Conditions = player.conditions
	if c == null or c.active.is_empty():
		return
	var best: ConditionDef = null
	for d: ConditionDef in c.active:
		if d.screen_tint > 0.0 and (best == null or d.screen_tint > best.screen_tint):
			best = d
	if best == null:
		return
	var k := best.screen_tint * (0.8 + 0.2 * sin(_now() * TAU * 1.2)) * minf(c.left_frac(best) * 4.0, 1.0)
	var w := minf(size.x, size.y) * 0.12
	for i in 5:
		var col := Color(best.color, k * 0.55 * (1.0 - i / 5.0))
		var d := w * i / 5.0
		draw_rect(Rect2(0.0, d, size.x, w / 5.0), col)
		draw_rect(Rect2(0.0, size.y - d - w / 5.0, size.x, w / 5.0), col)
		draw_rect(Rect2(d, 0.0, w / 5.0, size.y), col)
		draw_rect(Rect2(size.x - d - w / 5.0, 0.0, w / 5.0, size.y), col)
