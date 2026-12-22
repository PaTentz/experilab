class_name Hud
extends Control
## Crosshair, hitmarker, dash charge pips, speed lines, speed readout, kill counter.
## Listens to the player's gun via signals.

@export var player: Player

@export_group("Indicators")
@export var show_speed := false           ## shows your speed as a number under the crosshair
@export var crosshair := true              ## shows a crosshair (off: nothing in the middle, but hit markers and the grapple dot still show)
@export_enum("Bar (bottom left)", "Ring (round the crosshair)", "Both") var reload_style := 2   ## where the active-reload timing shows: a bar in the panel at the bottom left, a ring around the crosshair, or both
@export var reload_ring_radius := 36.0     ## how far the reload ring sits from the centre of the screen, in pixels
@export var weapon_crosshairs := true      ## each gun has its own crosshair that grows and shrinks with its real accuracy (off: one fixed cross)
@export_group("Whole HUD")
## How solid everything on the HUD is, all at once (health, ammo, crosshair, rings, arrows, speed lines, the flashes over the screen): 1 = solid, 0 = nothing on screen. Damage numbers and enemies' bars have their own.
@export_range(0.0, 1.0, 0.05) var hud_opacity := 1.0:
	set(v):
		hud_opacity = v
		modulate.a = v   # (a boss kill fades it from here: KillMoment)
## How solid the box at the bottom left is (weapon, ammo, health, dashes).
@export_range(0.0, 1.0, 0.05) var panel_opacity := 1.0:
	set(v):
		panel_opacity = v
		if _panel_layer != null:
			_panel_layer.modulate.a = v
## How wide each dash rectangle in that box is, in pixels.
@export_range(2.0, 60.0, 0.5) var dash_box_width := 18.0
## How tall each dash rectangle is, in pixels. Less = thin bars, more = blocks.
@export_range(2.0, 30.0, 0.5) var dash_box_height := 8.0
## The space between the dash rectangles, in pixels.
@export_range(0.0, 20.0, 0.5) var dash_box_gap := 4.0

@export_group("Crosshair look")
@export var crosshair_color := Color(1.0, 1.0, 1.0, 0.95)        ## the crosshair's colour, for every weapon (the curves the sword can have start from it)
@export_range(0.0, 1.0, 0.05) var crosshair_opacity := 1.0   ## how solid the crosshair and its dark edge are: 1 = solid, 0 = gone
@export var crosshair_edge_color := Color(0.1, 0.05, 0.2, 0.8)   ## the dark edge round the crosshair, the hit marker, the rings and the words under it. More solid = reads better on bright walls
@export_range(0.5, 4.0, 0.1) var crosshair_dot_size := 2.2   ## how big the dot crosshair is, for every gun that uses the dot (the white, its radius in pixels). Less = a smaller, sharper dot; more = easier to see
@export_range(0.2, 4.0, 0.05) var crosshair_dot_width := 1.0   ## the dot's width, times its size: 1 = round, 2 = twice as wide (a dash), 0.5 = half as wide
@export_range(0.2, 4.0, 0.05) var crosshair_dot_height := 1.0   ## the dot's height, times its size: 1 = round, 2 = twice as tall, 0.5 = half as tall (a flat line)
@export_range(1.0, 20.0, 0.5) var small_cross_size := 3.5   ## the small cross: how long each of its four lines is, from the middle, in pixels. Less = tinier
@export_range(0.5, 6.0, 0.25) var small_cross_thickness := 1.5   ## the small cross: how thick its lines are, in pixels
@export_range(0.0, 15.0, 0.5) var small_cross_gap := 0.0   ## the small cross: the empty space in its middle, in pixels. 0 = a full plus, more = four separate lines
@export_range(0.0, 3.0, 0.1) var crosshair_edge := 1.0   ## how thick the dark edge round every crosshair is, in pixels on each side of its lines (round the dots a little more, x1.3). Less = more of it is white (0 = no edge, hard to see on bright walls); more = a heavier outline
@export_range(0.3, 3.0, 0.05) var crosshair_size := 1.0   ## how big the cross and the circle crosshairs are: the length and thickness of their lines and the circle's middle dot (the gap and the circle still show the real spread). Less = smaller and finer; more = bigger and bolder

@export_group("Lava warning")
@export_range(0.0, 1.0, 0.05) var lava_opacity := 1.0    ## how strong the lava warning at the bottom is: 1 = as normal, 0 = gone
@export var lava_warning := true          ## an orange band at the bottom of the screen when the floor under you is about to turn to lava, or you are in lava
@export_group("Hit marker")
@export var hit_marker := true   ## a small X on the crosshair when you hit something (orange = weak spot, red = kill)
@export_range(0.0, 1.0, 0.05) var hit_marker_opacity := 1.0   ## how solid the X is: 1 = solid, 0 = gone
@export var hit_marker_color := Color(1.0, 1.0, 1.0)             ## the colour of the X on a normal hit
@export var hit_marker_weak_color := Color(1.0, 0.55, 0.1)       ## the colour of the X on a weak spot
@export var hit_marker_kill_color := Color(1.0, 0.15, 0.25)      ## the colour of the X on a kill
@export_range(0.2, 4.0, 0.05) var hit_marker_size := 1.0      ## how big the X is (1 = normal)
@export_range(0.0, 0.5, 0.01) var hit_marker_fade_in := 0.0   ## how long the X takes to appear, in seconds. 0 = at once (the snappiest)
@export_range(0.05, 1.0, 0.01) var hit_marker_time := 0.2     ## how long the X takes to fade, in seconds

@export_group("Rings round the crosshair")
@export_range(0.0, 1.0, 0.05) var ring_opacity := 1.0    ## how solid the ring with your health and dashes is: 1 = solid, 0 = gone
@export_range(0.0, 1.0, 0.05) var gauge_opacity := 1.0   ## how solid the reload ring, the charge, the sword's guard, the hook's ring and the low ammo count are: 1 = solid, 0 = gone
@export var reload_sweet_color := Color(1.0, 0.62, 0.2)   ## the colour of the sweet spot on the reload ring, and of the burst when you hit it
@export var charge_color := Color(0.3, 0.95, 1.0)         ## the colour of the ring that fills while you charge a shot
@export_range(0.3, 3.0, 0.05) var gauge_size := 1.0      ## how big those are (1 = normal)

@export_group("Words under the crosshair")
@export var interact_prompt := true        ## shows a prompt like "e  enter molto" when something you can use is in reach
@export_range(0.0, 1.0, 0.05) var prompt_fade_in := 0.0    ## how long that prompt takes to appear, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_fade_out := 0.0   ## how long that prompt takes to go away, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_opacity := 1.0   ## how solid that prompt is (and the word "dodge", when it's on): 1 = solid, 0 = gone
@export_range(0.3, 4.0, 0.05) var prompt_size := 1.0      ## how big they are (1 = normal)

@export_group("Flashes over the screen")
@export_range(0.0, 1.0, 0.01) var hurt_flash := 0.22       ## how red the whole screen flashes when you're hit. 0 = none
@export var hurt_flash_color := Color(1.0, 0.1, 0.2)       ## the colour of that flash
@export_range(0.0, 1.0, 0.01) var hurt_flash_fade_in := 0.0 ## how long that red takes to come up, in seconds. 0 = at once, more = it swells instead of flashing
@export_range(0.05, 2.0, 0.05) var hurt_flash_time := 0.35 ## how long that red takes to fade, in seconds
@export_range(0.0, 1.0, 0.05) var parry_ring := 1.0        ## how solid the cyan ring bursting from the crosshair on a parry is. 0 = none
@export_range(0.0, 1.0, 0.01) var parry_ring_fade_in := 0.0 ## how long that ring takes to appear, in seconds. 0 = at once
@export_range(0.05, 2.0, 0.05) var parry_ring_time := 0.4   ## how long that ring takes to fade out, in seconds
@export_range(0.0, 1.0, 0.01) var dodge_fade_in := 0.0      ## how long the perfect dodge's frame and word take to appear, in seconds. 0 = at once
@export_range(0.05, 3.0, 0.05) var dodge_time := 0.5        ## how long they take to fade out, in seconds
@export_range(0.0, 1.0, 0.05) var dodge_frame := 0.45      ## how solid the cyan frame round the screen on a perfect dodge is. 0 = none
@export var dodge_word := false   ## shows the word "dodge" under the crosshair on a perfect dodge
@export_range(0.0, 1.0, 0.05) var condition_edge := 1.0    ## how strong the colour at the screen's edges is while you burn, freeze and so on. 0 = none

@export_group("Corner counters")
@export_range(0.0, 1.0, 0.05) var corner_opacity := 1.0    ## how solid the kills, coins, the weapon list when you switch and your conditions' boxes are. 0 = gone
@export var kill_counter := true:   ## shows your kills in the top-left once you've killed something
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
## How long those parts, and the ring round the crosshair, take to come up, in seconds. 0 = there at once.
@export_range(0.0, 2.0, 0.05) var fade_in_time := 0.0
## How long they take to go away once their time is up, in seconds. 0 = gone at once, more = they melt away.
@export_range(0.0, 3.0, 0.05) var fade_out_time := 0.5
## Your health (left) and dash charges (right) as a thin ring round the crosshair, shown for
## a moment when they change; low health stays (the pause menu's "crosshair ring" too).
@export var crosshair_ring := true
## How far from the centre that ring sits, in pixels.
@export var ring_radius := 50.0
## Keeps the ring this many pixels outside the gun's spread circle, pushing it out when the spread grows (the sniper from the hip). 0 = off: the ring sits exactly at Ring Radius, even on top of the spread.
@export_range(0.0, 40.0, 0.5) var ring_space_from_spread := 0.0
## How far apart the dash dots on the crosshair ring sit, in pixels.
@export var dash_dot_gap := 11.0
## How long (seconds) the ring stays after a change before it fades.
@export var ring_fade_after := 1.0
## The ring never fades: your health and dashes always show round the crosshair.
@export var ring_always := false
## Your dashes as small dots (as it was) instead of arc pieces mirroring the health arc.
@export var dashes_as_dots := false
## How thick the ring's arcs are, in pixels. More = bolder and easier to read at a glance (ULTRAKILL's biggest is very thick); less = a hairline.
@export_range(0.5, 20.0, 0.5) var ring_thickness := 2.5
## How much of the circle each side covers, in degrees (health on the left, dashes on the right). More = long arcs that nearly meet top and bottom.
@export_range(10.0, 170.0, 0.5) var ring_arc := 74.5
## The gap between the dash pieces, in degrees. 0 = one unbroken arc.
@export_range(0.0, 30.0, 0.5) var dash_gap := 4.0
## How thick the dark edge round the ring's arcs is, in pixels on each side (its colour is Crosshair Edge Color). 0 = none (hard to see on bright walls).
@export_range(0.0, 6.0, 0.25) var ring_edge := 1.25
## The colour of the empty part of the arcs (health lost, dashes used).
@export var ring_empty_color := Color(1.0, 1.0, 1.0, 0.12)
## A gun that heats (the AR): an arc under the crosshair, on the ring, fills as it heats (left to right), flickers when
## it's nearly overheated and pulses while it's overheated. Gone once it's cold. Thickness and edge: the ring's.
@export var heat_arc := true
## How wide that arc is, in degrees.
@export_range(10.0, 170.0, 0.5) var heat_arc_span := 60.0
## How far outside the ring it sits, in pixels (it clears wide health and dash arcs). 0 = on the ring itself.
@export_range(0.0, 40.0, 0.5) var heat_arc_gap := 4.0
## Its colour while it's warm, ...
@export var heat_color := Color(1.0, 0.42, 0.1)
## ... nearly overheated, ...
@export var heat_full_color := Color(1.0, 0.92, 0.7)
## ... and overheated (it can't fire).
@export var overheat_color := Color(1.0, 0.12, 0.06)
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
@export var speed_lines_color := Color.WHITE   ## the colour of the streaks; the colour's own transparency counts too. With the sword in hand they start from this and go to gold as you speed up (speed_lines_sword_colors off = always this)
@export var speed_lines := true   ## streaks at the edges of the screen when you go fast; more and brighter the faster you go (falling and dives count too)
@export var speed_lines_follow := true   ## the streaks come from where you are really heading and stream past you: they burst out of that point going forward, run flat across going sideways, up past you falling, into the middle going back (off: they always creep in to the middle of the screen, whichever way you go)
@export var speed_lines_from := 13.0   ## the speed (m/s) where the first faint streaks show (running is 9.5, a dash about 26)
@export var speed_lines_full := 40.0   ## the speed (m/s) where the streaks are at their thickest (lower = full streaks sooner)
@export_range(0.2, 5.0, 0.1) var speed_lines_fade := 1.0   ## how slowly each streak fades in and out again: 1 = quick flickers (about 0.15 seconds), 3 = long soft ones
@export_range(0.0, 2.0) var speed_lines_strength := 1.0   ## how bright the streaks are (0 = none, 2 = twice as bright)
@export_range(0, 150) var speed_lines_count := 36   ## how many streaks there are at full speed (the first faint ones are a sixth of that). More = a denser rush, less = a few clean streaks
@export_range(0.2, 4.0, 0.05) var speed_lines_thickness := 1.0   ## how thick each streak is (1 = 1.5 to 4 pixels). More = bolder, heavier lines
@export_range(0.1, 3.0, 0.05) var speed_lines_length := 1.4   ## how long each streak is. Its end near the middle stays where it is (speed_lines_clear_center); more = it grows outward, toward the edge of the screen and past it
@export_range(0.0, 0.95, 0.01) var speed_lines_clear_center := 0.55   ## how much of the middle of the screen stays empty: no streak ever comes into it, however long. 0 = they start right at your crosshair, 0.55 = a bit over half of the way to the edges is free, 0.9 = only at the very edges
@export_range(0.0, 5.0, 0.1) var speed_lines_slide := 1.0   ## how fast each streak streams past while it lives: outward when you go forward, inward when you go back, across when you go sideways. 0 = they stand still, more = they rush
@export_range(0.0, 2.0, 0.05) var speed_lines_dash := 1.0   ## how strongly a dash flashes them on, whatever your speed. 0 = a dash adds nothing
@export_range(0.0, 1.0, 0.05) var speed_lines_top_bottom := 1.0   ## 1 = streaks all round the screen; less = fewer over and under you; 0 = only at the left and right edges
@export var speed_lines_pointed := false   ## each streak thins to a point at its inner end (off: the same thickness all along)
@export var speed_lines_sword_colors := true   ## with the sword in hand the streaks go from their own colour to gold as your speed raises its damage, all gold at the most speed gives (off: always speed_lines_color)

@onready var speed_label: Label = $SpeedLabel
@onready var kills_label: Label = $KillsLabel
@onready var help_label: Label = $HelpLabel

var ring: ThreatRing   ## what you can't see: the boss, attacks, what hit you
var _hit := 0.0
var _kill := false
var _crit := false
var _armored := false
var _kills := 0
var coins_label: Label   ## your coins (Wallet), under the kill counter
var _coin_pop: Tween
var _streaks: Array[Dictionary] = []
var _streak_intensity := 0.0
var _streak_more := 1.0   ## past speed_lines_full: how many times more and brighter (MoveFeel.fast_lines)
var _streak_way := Vector3.ZERO   ## where you are heading (m/s), following your velocity a little behind so the streaks glide round instead of twitching
const STREAK_TURN := 18.0   ## how quickly it follows (about 0.05 s behind)
const STREAK_SPREAD := 0.4   ## how far out from the empty middle they may start: this much of the way from its border to the edge of the screen
var _hurt := 0.0
var _parry := 0.0
var perfect_flash := 0.0   ## a perfect reload's flash, 1 fading to 0 (the gun draws it on its reload ring)
var centre_free := false   ## (while it draws) nothing else owns the screen's centre: no scope, no wheel open
var drawers: Array[StringName] = []   ## (tests) who drew on the last frame: "crosshair:<id>" for an own crosshair, then each meter's id
var _dodge := 0.0              ## perfect dodge flash
var _changed := {}   ## what changed when (real seconds): "health", "dash", "ammo", "weapon", "coins", "kills"
var _seen := {}      ## their last values


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("hud")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	if player != null:
		player.hit_confirmed.connect(_on_hit_confirmed)   # (every hit of yours: guns, the sword, punches, projectiles)
		player.hurt.connect(_on_hurt)
		if player.healing != null:   # the ring's health side shows on a real heal (not the slow regen or rally)
			player.healing.healed.connect(func(_amount: float, why: String) -> void:
				if why != "regen" and why != "rally":
					_changed["ring_health"] = _now())
		player.did.connect(func(what: StringName) -> void:   # (your named moments: a parry or perfect guard bursts the cyan ring; a perfect reload flashes)
			if what == &"punch_parry" or what == &"perfect_guard":
				_parry = 1.0
			elif what == &"perfect_reload":
				perfect_flash = 1.0)
		player.perfect_dodged.connect(func() -> void: _dodge = 1.0)
	coins_label = Label.new()
	coins_label.name = "CoinsLabel"
	coins_label.add_theme_font_size_override("font_size", 17)
	coins_label.add_theme_color_override("font_color", Fx.COIN_GOLD)
	coins_label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.0))
	coins_label.add_theme_constant_override("outline_size", 4)
	coins_label.position = Vector2(24, 40)
	add_child(coins_label)
	_make_panel_layer()
	_make_gauge_layer()
	ring = ThreatRing.new()
	ring.player = player
	add_child(ring)
	add_to_group(&"pop_ups")   # (drawn again when the Lab changes a knob, paused too)
	Wallet.changed.connect(_on_coins)
	_update_kills()
	_update_help()
	_update_coins()


## Controls line follows the current sprint setting (changeable live in the Dev Lab).
## H folds it to a one-word reminder (remembered, like Lab groups).
var _help_pad := false


func _update_help() -> void:
	if hints_folded():
		help_label.text = "%s  show keys" % Keys.name_of("hints_toggle", false, false)
		help_label.modulate.a = 0.55
		_place_help(false)
		return
	help_label.modulate.a = 1.0
	var sprint_mode: bool = player != null and player.sprint_mode
	var move := ("%s sprint · %s dash" % [_key("sprint"), _key("dash")]) if sprint_mode else "%s dash" % _key("sprint")
	var held: WeaponDef = player.arsenal.def() if player != null else null   # (each weapon's own words: its file)
	var alt := _alt_word(held)
	var attack := "%s %s%s%s" % [_key("fire"), _fire_word(held), (" · %s %s" % [_key("aim"), alt]) if alt != "" else "",
		(" · %s reload" % _key("reload")) if player != null and player.held_handler() != null and player.held_handler().reloads() else ""]
	_help_pad = Pad.using_pad
	if Pad.using_pad:   # a controller: its own buttons, read from the layout you play with
		var bf := Pad.button_for
		var throws: bool = player != null and player.items != null and player.items.current(Item.THROW) != null
		help_label.text = "%s jump · %s dash · %s slide/slam · %s %s · %s %s · %s hook · %s punch/parry%s · %s %s\n" % [
			bf.call("jump"), bf.call("dash"), bf.call("slide"), bf.call("fire"), _fire_word(held),
			bf.call("aim"), alt if alt != "" else "aim", bf.call("grapple"), bf.call("melee"),
			(" · %s throw" % bf.call("throw")) if throws else "", bf.call("pad_use"), "use" if Ammo.none() else "reload/use"] \
			+ "%s last weapon (hold: wheel) · %s pause · %s mark · %s hide this" % [bf.call("pad_swap"), bf.call("pad_pause"), bf.call("pad_mark"), Keys.name_of("hints_toggle", false, false)]
		help_label.add_theme_font_size_override("font_size", 11)
		help_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_place_help(true)
		return
	# F2 only shows while an A/B runs (it does nothing otherwise). X heal has its own hint by the health bar.
	var ab := (" · %s A/B" % _key("ab_flip")) if Lab.ab_slot() != "" else ""
	# Two short lines (moves, then the rest) in a small font: one long line ran off the screen.
	help_label.text = "%s move · %s jump · %s crouch/slide/slam · %s · %s · %s punch/parry · %s hook · %s use\n" % [
		Keys.move_keys(), _key("jump"), _key("slide"), move, attack, _key("melee"), _key("grapple"), _key("interact")] \
		+ "%s restart · %s pause (codex there) · %s scores (online) · %s mark · %s lab%s · %s console · %s hide this" % [
		_key("restart"), _key("ui_cancel"), _key("scoreboard"), _key("run_mark"), _key("lab_toggle"), ab, _key("limbo_console_toggle"), _key("hints_toggle")]
	help_label.add_theme_font_size_override("font_size", 11)
	help_label.grow_vertical = Control.GROW_DIRECTION_BEGIN   # the second line goes up, not off the bottom
	_place_help(true)


## The keyboard key for an action, from the input map (Keys).
func _key(action: String) -> String:
	return Keys.name_of(action, false, false)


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
	if event.is_action_pressed("hints_toggle"):   # (H: the project's input map)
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
	if _rise("hit", _hit > 0.0, hit_marker_fade_in, delta):
		_hit = maxf(_hit - delta / maxf(hit_marker_time, 0.01), 0.0)
	if _rise("hurt", _hurt > 0.0, hurt_flash_fade_in, delta):
		_hurt = maxf(_hurt - delta / maxf(hurt_flash_time, 0.01), 0.0)
	if _rise("parry", _parry > 0.0, parry_ring_fade_in, delta):
		_parry = maxf(_parry - delta / maxf(parry_ring_time, 0.01), 0.0)
	if _rise("dodge", _dodge > 0.0, dodge_fade_in, delta):
		_dodge = maxf(_dodge - delta / maxf(dodge_time, 0.01), 0.0)
	perfect_flash = maxf(perfect_flash - delta * 1.2, 0.0)
	if player != null:
		if Engine.get_process_frames() % 30 == 0:
			_update_help()
		speed_label.visible = show_speed
		if show_speed:   # (only when shown, and only what changed: setting these re-lays the label)
			var spd := player.velocity.length()   # (up and down too: what damage and healing count)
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
	return maxf(pow(t, 0.6), minf(player.dash.flash * speed_lines_dash, 1.0))


## The streaks' colour: speed_lines_color, or from there to the held weapon's own (WeaponHandler.speed_tint: the sword's
## gold for the damage your speed gives).
func lines_color_now() -> Color:
	var h := player.held_handler() if speed_lines_sword_colors and player != null else null
	if h != null:
		return h.speed_tint(speed_lines_color)
	return speed_lines_color


## Speed-line streaks: each lives ~0.15 s, fades in/out and streams along,
## so the effect flows instead of strobing every frame.
func _update_streaks(delta: float) -> void:
	var fxv := speed_amount()
	_streak_intensity = lerpf(_streak_intensity, fxv, 1.0 - exp(-12.0 * delta))
	for i in range(_streaks.size() - 1, -1, -1):
		_streaks[i]["life"] -= delta
		if _streaks[i]["life"] <= 0.0:
			_streaks.remove_at(i)
	if player != null:
		_streak_way = _streak_way.lerp(player.velocity, 1.0 - exp(-STREAK_TURN * delta))
	_streak_more = 1.0 + player.move_feel.fast_lines * player.move_feel.past(player.velocity.length(), speed_lines_full) if player != null else 1.0
	var wanted := int(speed_lines_count * (1.0 + 5.0 * _streak_intensity) / 6.0 * _streak_more) if _streak_intensity > 0.02 else 0
	if _streaks.size() >= wanted:
		return
	var way := _way_on_screen()
	while _streaks.size() < wanted:
		_streaks.append(_new_streak(way))


## Where you're heading as you see it, 1 long: x = right, y = down the screen, z = into it.
## Switched off (speed_lines_follow) = always the same: the lines creep in to the middle, as if you went backwards.
func _way_on_screen() -> Vector3:
	if not speed_lines_follow:
		return Vector3(0.0, 0.0, -1.0)
	if player == null or _streak_way.length() < 0.5:   # (a dash from a standstill, its first frame)
		return Vector3(0.0, 0.0, 1.0)
	var v := (player.camera.global_basis.orthonormalized().inverse() * _streak_way).normalized()
	return Vector3(v.x, -v.y, -v.z)


## One streak, for going `way` (_way_on_screen). It streams the way the air there would pass you: out of the point
## you're heading to (the middle when you go straight ahead), flat across when you go sideways, into the middle
## when you go back. It starts outside the empty middle and reaches outward from there, and keeps its path for its short life.
func _new_streak(way: Vector3) -> Dictionary:
	var half := size * 0.5
	var edge := size.length() * 0.5
	var max_life := randf_range(0.1, 0.22) * speed_lines_fade
	var ang := randf_range(-1.0, 1.0) * lerpf(PI / 6.0, PI * 0.5, speed_lines_top_bottom) + (PI if randf() < 0.5 else 0.0)   # (a side, then how far up or down from it)
	var dirv := Vector2.from_angle(ang)
	var long := edge * randf_range(0.15, 0.45) * speed_lines_length
	var across := Vector2(way.x, way.y).length()   # 0 = straight ahead or back, 1 = sideways, up or down
	# Where its inner end sits: the empty middle is an oval shaped like the screen (a round one would leave no room over
	# and under you), and they start at different distances outside it, or you'd see the oval.
	var oval := speed_lines_clear_center / (dirv / half).length()
	var border := minf(half.x / maxf(absf(dirv.x), 0.001), half.y / maxf(absf(dirv.y), 0.001))
	# (a flat one over or under you stays at its height, so those lie all the way out to the edge of the screen, or it would be
	# empty there; falling, the same at your sides)
	var flat := absf(dirv.cross(Vector2(way.x, way.y)))   # 1 = it passes right over, under or beside you
	var from := pow(randf(), lerpf(1.0, 0.55, flat)) * lerpf(STREAK_SPREAD, 1.0, flat)   # (leaning to the edge, or the last strip stays thin)
	var place := dirv * maxf(lerpf(oval, border, from), edge * 0.05)
	var focal := half.y / tan(deg_to_rad(player.camera.fov if player != null else 75.0) * 0.5)
	var go := place / focal * way.z - Vector2(way.x, way.y)
	go = go.normalized() if go.length() > 0.001 else dirv
	var out := 1.0 if (go / half).dot(place / half) >= 0.0 else -1.0
	# A flat one that passes clear over or under the middle needn't start at your middle: it lies anywhere along its way.
	if absf((place / half).cross((go / half).normalized())) >= speed_lines_clear_center:
		place -= go * out * long * randf() * smoothstep(0.7, 1.0, across)
	# It streams over at most half of the room left to the edge of the screen: with a lot of drift it was gone before it faded in.
	var room := _to_screen_edge(place, go * out)
	return {
		"ang": ang, "life": max_life, "max": max_life,
		"w": randf_range(1.5, 4.0) * speed_lines_thickness,
		"mid": place,   # where its inner end is when it's closest to the middle of the screen (measured from there)
		"go": go,   # the way it streams
		"travel": minf(edge * max_life * 0.6 * speed_lines_slide, room * 0.5),
		"out": out,   # it reaches away from the middle: along `go`, or against it
		"across": across,
		"long": long,
	}


## How far it is from `from` to the edge of the screen, going `way` (1 long). Both measured from the middle.
func _to_screen_edge(from: Vector2, way: Vector2) -> float:
	var half := size * 0.5
	var x := (half.x * signf(way.x) - from.x) / way.x if absf(way.x) > 0.001 else INF
	var y := (half.y * signf(way.y) - from.y) / way.y if absf(way.y) > 0.001 else INF
	return maxf(minf(x, y), 0.0)


## A streak right now: its inner end and its outer end, from the middle of the screen. Streaming outward it starts at
## its place, streaming inward it ends there: never closer to the middle.
func streak_ends(s: Dictionary) -> PackedVector2Array:
	var go: Vector2 = s["go"]
	var left: float = s["life"] / s["max"]   # 1 = just made, 0 = gone
	var inner: Vector2 = s["mid"] + go * float(s["travel"]) * ((1.0 - left) if float(s["out"]) > 0.0 else -left)
	return PackedVector2Array([inner, inner + go * float(s["out"]) * float(s["long"])])


## A diamond (square on its corner) around p; closed = repeat the first point (for outlines).
func _diamond(p: Vector2, r: float, closed := false) -> PackedVector2Array:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	if closed:
		pts.append(pts[0])
	return pts


func _draw() -> void:
	_gauge_layer.pivot_offset = size * 0.5
	_gauge_layer.scale = Vector2.ONE * gauge_size
	_gauge_layer.modulate.a = gauge_opacity   # (what sits on the crosshair has its own sliders: the pop-up ones leave it alone)
	_gauge_layer.queue_redraw()
	var c := size * 0.5
	var outline := crosshair_edge_color
	var held: WeaponHandler = player.held_handler() if player != null else null   # (whoever works what you hold draws its own crosshair and meters)
	centre_free = _centre_free()   # (the scope and the wheels own the centre)
	drawers.clear()
	if Pad.wheel_open and player != null:
		_draw_wheel(c, outline)
	elif player != null and player.loadout != null and player.loadout.radial_open:
		_draw_radial(c, outline)

	# Speed lines
	var lines_col := lines_color_now() if not _streaks.is_empty() else Color.WHITE
	var see := lines_col.a
	for s: Dictionary in _streaks:
		var ends := streak_ends(s)
		var t: float = 1.0 - s["life"] / s["max"]
		lines_col.a = see * sin(t * PI) * minf(0.3 * _streak_intensity * _streak_more * speed_lines_strength * player.move_feel.move_feel, 1.0)
		if speed_lines_pointed:   # (a thin wedge: a point inside, its full thickness at its outer end, or at the edge of the screen if it runs past it)
			var along := (ends[1] - ends[0]).normalized()
			var side := along.orthogonal() * float(s["w"]) * 0.5
			ends[1] = ends[0] + along * minf(ends[0].distance_to(ends[1]), _to_screen_edge(ends[0], along) + float(s["w"]) * 2.0)
			draw_colored_polygon(PackedVector2Array([c + ends[0], c + ends[1] + side, c + ends[1] - side]), lines_col)
		else:
			draw_line(c + ends[0], c + ends[1], lines_col, s["w"])

	if player != null and player.fight_feel.flash > 0.0:   # (a parry)
		draw_rect(Rect2(Vector2.ZERO, size), Color(player.fight_feel.parry_flash_color, player.fight_feel.flash * player.fight_feel.parry_flash_color.a))

	# Hurt flash
	if _hurt > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(hurt_flash_color, hurt_flash * _hurt * hurt_flash_color.a * _risen("hurt", hurt_flash_fade_in)))

	# Perfect dodge: a cyan frame round the screen and, switched on, the word under the crosshair
	if _dodge > 0.0:
		var t := 28.0 * _dodge
		var col := Color(UiStyle.MOVE, dodge_frame * _dodge * _risen("dodge", dodge_fade_in))
		draw_rect(Rect2(0.0, 0.0, size.x, t), col)
		draw_rect(Rect2(0.0, size.y - t, size.x, t), col)
		draw_rect(Rect2(0.0, t, t, size.y - t * 2.0), col)
		draw_rect(Rect2(size.x - t, t, t, size.y - t * 2.0), col)
		if dodge_word:
			var wa := _dodge * prompt_opacity * _risen("dodge", dodge_fade_in)
			draw_word("dodge", c + Vector2(0.0, 60.0 - _dodge * 10.0), Color(0.4, 1.0, 1.0, wa), outline)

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
		var rim := Color(outline, outline.a * crosshair_opacity)
		var white := Color(crosshair_color, crosshair_color.a * crosshair_opacity)
		if style == 1:   # circle: the cone itself, every pellet lands inside
			var k := crosshair_size
			var e := crosshair_edge
			draw_arc(c, cone, 0.0, TAU, 64, rim, 1.5 * k + 2.0 * e)
			draw_arc(c, cone, 0.0, TAU, 64, white, 1.5 * k)
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(c + d * (cone - 4.0 * k), c + d * (cone + 7.0 * k), rim, 2.0 * k + 2.0 * e)
				draw_line(c + d * (cone - 4.0 * k), c + d * (cone + 7.0 * k), white, 2.0 * k)
			UiStyle.dot(self, c, 1.8 * k + 1.3 * e, rim)
			UiStyle.dot(self, c, 1.8 * k, white)
		elif style == 3 and held != null and held.draw_crosshair(self, self, c, rim):   # its own (the sword)
			drawers.append(StringName("crosshair:" + String(held.event_id)))
		elif style == 2 or style == 4:   # dot, small cross: precise guns; a faint ring shows when the spread opens up
			draw_mark(self, c, style, rim, white)
			if dot_ring_shows(cone, style):
				draw_arc(c, cone, 0.0, TAU, 48, Color(white, 0.37 * white.a), 1.5)
		else:   # cross: the gap between the lines is the spread (2 px minimum, so the centre stays visible)
			var k := crosshair_size
			var gap := maxf(2.0 * k, cone) if style == 0 else 5.0 * k
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(c + d * gap, c + d * (gap + 8.0 * k), rim, 2.0 * k + 2.0 * crosshair_edge)
				draw_line(c + d * gap, c + d * (gap + 8.0 * k), white, 2.0 * k)
		if held != null:
			held.draw_with_crosshair(self, self, c, rim, cone)

	# Interact prompt under the crosshair ("e  enter molto")
	if interact_prompt and not Talk.is_open and player != null and player.interactor != null:   # (mid-talk: the talk shows its own keys)
		var ptxt: String = player.interactor.prompt()
		var dt := get_process_delta_time()
		if ptxt != "":
			_rise("prompt", true, prompt_fade_in, dt)
			_prompt_was = ptxt
		else:   # (the last one, on its way out)
			_up["prompt"] = maxf(float(_up.get("prompt", 0.0)) - dt / prompt_fade_out, 0.0) if prompt_fade_out > 0.0 else 0.0
			ptxt = _prompt_was if float(_up["prompt"]) > 0.0 else ""
		if ptxt != "":
			var up := float(_up["prompt"])
			var pfont := get_theme_default_font()
			var pw := pfont.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			var pat := Vector2(-pw * 0.5, 0.0)
			_scaled_at(c + Vector2(0.0, 96.0), prompt_size)
			draw_string_outline(pfont, pat, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(outline, outline.a * prompt_opacity * up))
			draw_string(pfont, pat, ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.95 * prompt_opacity * up))
			draw_set_transform(Vector2.ZERO)

	# Meters round the crosshair: the held weapon's (a reload ring, the guard meter) and your
	# moves' (the hook's ring). Whoever has a draw_meter draws its own, on the gauge layer (_draw_gauges).
	if player != null:
		if held != null:
			drawers.append(held.event_id)
		if player.abilities != null:
			for a: Ability in player.abilities.all():
				if a.has_meter():
					drawers.append(a.id)

	# Parry: cyan ring bursting out of the crosshair
	if _parry > 0.0:
		var pr := 18.0 + (1.0 - _parry) * 40.0
		draw_arc(c, pr, 0.0, TAU, 48, Color(player.fight_feel.parry_color, _parry * parry_ring * player.fight_feel.parry_color.a * _risen("parry", parry_ring_fade_in)), 3.0 + 3.0 * _parry)

	# Hitmarker: grey = bounced off armor, white = hit, orange = weak spot, big red = kill
	if _hit > 0.0 and hit_marker:
		var up := _risen("hit", hit_marker_fade_in)
		var hc := Color(hit_marker_color, _hit * hit_marker_color.a * up)
		var mark_len := 9.0
		var width := 3.0
		if _armored:
			hc = Color(0.6, 0.7, 0.8, _hit * 0.8 * up)
			mark_len = 5.0
			width = 2.0
		if _crit:
			hc = Color(hit_marker_weak_color, _hit * hit_marker_weak_color.a * up)
			mark_len = 12.0
		if _kill:
			hc = Color(hit_marker_kill_color, _hit * hit_marker_kill_color.a * up)
			mark_len = 16.0
			width = 4.0
		var r := 10.0 + (1.0 - _hit) * 6.0
		hc.a *= hit_marker_opacity
		var under := Color(outline, outline.a * hit_marker_opacity)
		draw_set_transform(c, 0.0, Vector2.ONE * hit_marker_size)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(n * r, n * (r + mark_len), under, width + 2.0)
			draw_line(n * r, n * (r + mark_len), hc, width)
		draw_set_transform(Vector2.ZERO)

	if player != null:
		if lava_warning:
			_draw_lava_warning()
		if crosshair_ring_on() and centre_free and not player.crawling:
			_draw_crosshair_ring(c)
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
			UiStyle.dot(self, at, 38.0, Color(UiStyle.CYAN, 0.25))
			draw_line(c + dir * 22.0, c + dir * (radius - 40.0), Color(UiStyle.CYAN, 0.5), 2.0)
		var p := at + Vector2(-sw * 0.5, fs * 0.35)
		draw_string_outline(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, outline)
		draw_string(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.CYAN if lit else (UiStyle.GOLD if held else Color(1, 1, 1, 0.8)))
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
			UiStyle.dot(self, at, 38.0, Color(UiStyle.CYAN, 0.25))
		var p := at + Vector2(-sw * 0.5, fs * 0.35)
		draw_string_outline(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, outline)
		draw_string(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.CYAN if lit else (UiStyle.GOLD if held else Color(1, 1, 1, 0.8)))
		var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		UiStyle.hud_text(self, at + Vector2(-kw * 0.5, -fs * 0.9), key, 12, Color(1, 1, 1, 0.45), font)
	if lit_dir != Vector2.ZERO:
		draw_line(c + lit_dir * 22.0, c + lit_dir * (radius - 40.0), Color(UiStyle.CYAN, 0.5), 2.0)
	var hint := "move the mouse to a weapon, let go of B"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	UiStyle.hud_text(self, c + Vector2(-hw * 0.5, radius + 70.0), hint, 13, Color(1, 1, 1, 0.6), font)

# ---------------------------------------------------------------- warnings

func _on_hurt(_amount: float) -> void:
	_changed["ring_health"] = _now()
	_hurt = 1.0


## You're in a hurting liquid (anything in group "lava" whose danger_under_player() is above 0):
## a red glow from the bottom and the liquid kind's own warning (warning_text()).
func _draw_lava_warning() -> void:
	var danger := 0
	var text := "LAVA!"
	for lava: Node in get_tree().get_nodes_in_group("lava"):
		var d := int(lava.call("danger_under_player"))
		if d > danger and lava.has_method("warning_text"):
			text = str(lava.call("warning_text"))
		danger = maxi(danger, d)
	if danger == 0:
		return
	var blink := fmod(Time.get_ticks_msec() / 1000.0 * 6.0, 1.0) < 0.6
	var col := Color(1.0, 0.2, 0.05)
	var h := 90.0
	for i in 6:   # soft gradient up from the bottom edge
		var a := (0.28 if blink else 0.16) * (1.0 - i / 6.0) * lava_opacity
		draw_rect(Rect2(0.0, size.y - h * (i + 1) / 6.0, size.x, h / 6.0), Color(col, a))
	if text == "":
		return
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var at := Vector2((size.x - w) * 0.5, size.y - 120.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8 * lava_opacity))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(col.lightened(0.3), lava_opacity))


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
	if player.test_launcher != null and player.test_launcher.on:   # (the Lab's test launcher has right mouse)
		return "test launcher"
	var a := d.second_now(player.arsenal.held_stats())   # (a gun that can't aim, with nothing else on it, says nothing)
	return a.word if a != null else ""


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


## The dot (2) or the small cross (4), with its dark edge: for the guns that use one, and the sword.
func draw_mark(cv: CanvasItem, c: Vector2, style: int, rim: Color, col: Color) -> void:
	if style == 4:
		var w := small_cross_thickness * 0.5
		var to := small_cross_gap + small_cross_size
		if crosshair_edge > 0.0:
			_plus(cv, c, w + crosshair_edge, small_cross_gap - crosshair_edge, to + crosshair_edge, rim)
		_plus(cv, c, w, small_cross_gap, to, col)
		return
	var dot_r := Vector2(crosshair_dot_width, crosshair_dot_height) * crosshair_dot_size
	UiStyle.oval(cv, c, dot_r + Vector2.ONE * 1.3 * crosshair_edge, rim)
	UiStyle.oval(cv, c, dot_r, col)


## A plus of four bars, each `w` to either side of its line, running from `from` to `to` pixels out;
## no part is drawn twice, so a see-through colour stays even.
func _plus(cv: CanvasItem, c: Vector2, w: float, from: float, to: float, col: Color) -> void:
	if from <= 0.0:
		cv.draw_rect(Rect2(c - Vector2(w, w), Vector2(w, w) * 2.0), col)
	from = maxf(from, w)   # (the bars start past the middle square, drawn or not)
	if to <= from:
		return
	var n := to - from
	cv.draw_rect(Rect2(c + Vector2(from, -w), Vector2(n, w * 2.0)), col)
	cv.draw_rect(Rect2(c + Vector2(-to, -w), Vector2(n, w * 2.0)), col)
	cv.draw_rect(Rect2(c + Vector2(-w, from), Vector2(w * 2.0, n)), col)
	cv.draw_rect(Rect2(c + Vector2(-w, -to), Vector2(w * 2.0, n)), col)


## The faint spread ring of the dot (and the small cross: style 4) shows as soon as the spread is wider than
## the mark (it used to wait for 6 px, so the AR's whole spread hid under the dot).
func dot_ring_shows(cone: float, style := 2) -> bool:
	if style == 4:
		return cone > small_cross_gap + small_cross_size + crosshair_edge + 1.2
	return cone > crosshair_dot_size * maxf(crosshair_dot_width, crosshair_dot_height) + 1.3 * crosshair_edge + 1.2


## Pixels from the centre to the edge of the live spread: every bullet lands inside.
## From the gun's real spread and the camera's real field of view, so stance, Lab
## spread, aiming and the Settings field of view all keep it honest. 0 = crosshairs off.
func spread_radius() -> float:
	if crosshair_style() < 0:
		return 0.0
	var h := player.held_handler()   # (the live spread of whoever works what you hold)
	var half_fov := deg_to_rad(player.camera.fov) * 0.5   # Camera3D fov is vertical
	return (h.current_spread() if h != null else 0.0) / tan(half_fov) * size.y * 0.5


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
var _prompt_was := ""   ## the last prompt shown (it fades out)


## Notes what changed (for the parts that show on change), and fades the corner counters.
func _track_changes() -> void:
	if player == null:
		return
	var now := _now()
	var vals := {
		"health": snappedf(player.health, 0.5),
		"dash": snappedf(player.dash.charges, 0.25) if player.dash != null else 0.0,
		"ammo": player.held_handler().count() if player.held_handler() != null else -1,   # (its count: a gun's ammo)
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
	kills_label.modulate.a = shown("kills") * corner_opacity
	coins_label.modulate.a = shown("coins") * corner_opacity


## Notes a show-on-change part of someone else's (the sword's curves): `val` went up since last time = it changed now.
## (Going down doesn't count, as a dash's refill doesn't for the ring: it would stay up till long after it's empty.)
func note_rise(what: String, val: float) -> void:
	if _seen.has(what) and val > float(_seen[what]):
		_changed[what] = _now()
	_seen[what] = val


## How visible a show-on-change part is now (1 = just changed or always on, fading to 0).
## `after`, `fade_in`, `fade_out`: its own times in seconds (below 0 = the HUD's).
func shown(what: String, after := -1.0, fade_in := -1.0, fade_out := -1.0) -> float:
	if always_on():
		return 1.0
	var wait := fade_after if after < 0.0 else after
	var come := fade_in_time if fade_in < 0.0 else fade_in
	var go := fade_out_time if fade_out < 0.0 else fade_out
	var since := _now() - float(_changed.get(what, -100.0))
	if since >= wait + go:
		_came.erase(what)
		return 0.0
	if not _came.has(what):   # (a change while it's up doesn't fade it in again)
		_came[what] = _changed[what]
	var up := clampf((_now() - float(_came[what])) / come, 0.0, 1.0) if come > 0.0 else 1.0
	return up * clampf(1.0 - (since - wait) / maxf(go, 0.001), 0.0, 1.0)


var _came := {}   ## when each show-on-change part came up
var _up := {}     ## how far each flash or mark has faded in, 0..1 ("hit", "hurt", "parry", "dodge", "prompt", "arrow")


## Fades `what` in over `secs` while it's `on` (one that's already up stays up: quick hits never restart
## it). True once it's all there: only then does it start to fade out.
func _rise(what: String, on: bool, secs: float, delta: float) -> bool:
	_up[what] = 0.0 if not on else 1.0 if secs <= 0.0 else minf(float(_up.get(what, 0.0)) + delta / secs, 1.0)
	return float(_up[what]) >= 1.0


func _risen(what: String, secs: float) -> float:
	return 1.0 if secs <= 0.0 else float(_up.get(what, 0.0))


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
			_draw_panel(_panel_layer, Color(UiStyle.PANEL, 0.8)))
	_panel_layer.add_to_group(&"pop_ups")   # (a colour changed in the Lab: drawn again)
	_panel_layer.modulate.a = panel_opacity
	add_child(_panel_layer)
	move_child(_panel_layer, 0)


## What fills and empties round the crosshair (a reload, a charge, the guard, the hook's ring, low
## ammo): a layer of its own, so gauge_opacity and gauge_size hold for whatever draws there.
var _gauge_layer: Control


func _make_gauge_layer() -> void:
	_gauge_layer = Control.new()
	_gauge_layer.name = "GaugeLayer"
	_gauge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gauge_layer.draw.connect(_draw_gauges)
	add_child(_gauge_layer)


func _draw_gauges() -> void:
	if player == null or not is_instance_valid(player):
		return
	var c := size * 0.5
	var outline := crosshair_edge_color
	var held: WeaponHandler = player.held_handler()
	if held != null:
		if crosshair and not player.scoped() and not player.crawling:
			held.draw_over_crosshair(self, _gauge_layer, c, outline, crosshair_style(), spread_radius())
		held.draw_meter(self, _gauge_layer, c, outline)
	if player.abilities != null:
		for a: Ability in player.abilities.all():
			if a.has_meter():
				a.draw_meter(self, _gauge_layer, c, outline)


## Nothing else owns the screen's centre: no scope, no wheel open.
func _centre_free() -> bool:
	return player != null and not player.scoped() and not Pad.wheel_open and not (player.loadout != null and player.loadout.radial_open)


## What's drawn next is round `at`, this big (draw_set_transform(Vector2.ZERO) ends it).
func _scaled_at(at: Vector2, k: float) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * k)


const WORD_SIZE := 26   ## the word for what you just did ("dodge"): this big, times prompt_size


## That word, its middle over `at` (which is on its baseline).
func draw_word(word: String, at: Vector2, col: Color, outline: Color) -> void:
	var font := get_theme_default_font()
	var from := Vector2(-font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE).x * 0.5, 0.0)
	_scaled_at(at, prompt_size)
	draw_string_outline(font, from, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, 6, Color(outline, outline.a * col.a))
	draw_string(font, from, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, col)
	draw_set_transform(Vector2.ZERO)


## Everything the panel shows, as values: when this changes, the panel is drawn again.
func _panel_state() -> Array:
	var held := player.held_handler()
	_panel_ro = held.readout(player.arsenal.def(), self) if held != null else {}
	_panel_wa = 0.0 if held == null else (1.0 if _panel_ro.get("show", false) else maxf(shown("weapon"), shown("ammo") if _panel_ro.get("counts", false) else 0.0))   # (carrying nothing: no weapon part)
	var s: Array = [dash_box_width, dash_box_height, dash_box_gap, corner_opacity, size, held, _panel_ro, _panel_wa, shown("weapon"), player.health, player.max_health]
	var heal := player.healing
	if heal != null:
		s.append_array([heal.rally_amount, heal.hard_damage, heal.hard])
	if player.abilities != null:   # (every move with charges: the dash)
		for a: Ability in player.abilities.all():
			s.append_array(a.charges_readout())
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
## charges: dash (rectangles), a throwable (diamonds), the heal flask (pips). Drawn on `cv`, the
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
	# Charges: your moves' (the dash), then the throwable, then the drink.
	var y := bottom - 13.0
	var x := x0 + 18.0
	for a: Ability in player.abilities.all():   # (a player always has its moves)
		var pips := a.charges_readout()
		if pips.is_empty():
			continue
		x -= 7.5   # (rectangles, filling left to right; x is their left edge)
		var lit := WAITING_DIM if pips.size() > 2 and pips[2] else 1.0   # (dim: not yet, its cooldown)
		for i in int(pips[1]):
			var box := Rect2(Vector2(x, y - dash_box_height * 0.5), Vector2(dash_box_width, dash_box_height))
			var fill := clampf(float(pips[0]) - float(i), 0.0, 1.0)
			cv.draw_rect(box.grow(2.0), outline)
			cv.draw_rect(box, Color(UiStyle.MOVE, 0.18))
			if fill >= 1.0:
				cv.draw_rect(box, Color(UiStyle.MOVE, UiStyle.MOVE.a * lit))
			elif fill > 0.0:
				cv.draw_rect(Rect2(box.position, Vector2(box.size.x * fill, box.size.y)), Color(UiStyle.MOVE, 0.55 * lit))
			x += dash_box_width + dash_box_gap
		x += 7.5 - dash_box_gap + 4.0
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
	var la := shown("weapon") * corner_opacity
	if la > 0.0:
		_draw_loadout(cv, font, Vector2(x0 + 4.0, top - 10.0), la)


## The top of the panel: the weapon's name, then what its handler reports (WeaponHandler.readout):
## a big number on the right (a gun's ammo and magazine, the sword's speed damage "x1.4"), a
## thin bar under them (the reload with its gold zone, the sword's momentum with its ticks), a
## line in place of the name (reloading) or a word after it ("perfect"). The same for any weapon.
func _draw_weapon_part(cv: CanvasItem, font: Font, at: Vector2, a: float, ro: Dictionary) -> void:
	var right := at.x + PANEL_W - 24.0
	var title := Weapons.title_of(player.arsenal.swap_to if player.arsenal.swapping else player.arsenal.weapon)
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


## "1 sword   2 pistol   3 assault rifle   4 shotgun" (what you carry, by their keys) over the
## panel when you switch, the one in your hands lit. A loadout shows every slot, an empty one as "2 -".
func _draw_loadout(cv: CanvasItem, font: Font, at: Vector2, a: float) -> void:
	var owned: Array[int] = player.arsenal.loadout()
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
		var kn: int = n + 1 if lo != null and lo.carry == Loadout.Carry.LOADOUT else player.arsenal.key_of(i)
		labels.append(("%d " % kn if kn > 0 else "") + (Weapons.title_of(i) if i >= 0 else "-"))   # (past 9: no key, just its name)
		total += UiStyle.hud_text_w(labels[-1], UiStyle.HUD_SMALL, font) + 10.0
	var px := UiStyle.HUD_SMALL if total <= PANEL_W else UiStyle.HUD_SMALL - 2   # (stays over the panel, clear of the boss bar)
	var x := at.x
	for n in row.size():
		var i := row[n]
		var label := labels[n]
		var held: bool = i >= 0 and i == player.arsenal.coming()
		UiStyle.hud_text(cv, Vector2(x, at.y), label, px, Color(UiStyle.INFO if held else UiStyle.HUD_DIM, (1.0 if held else 0.5) * a), font)
		x += UiStyle.hud_text_w(label, px, font) + 10.0


# ---------------------------------------------------------------- round the crosshair

const WAITING_DIM := 0.4   ## how bright your dashes are while you can't dash again yet (Dash Cooldown)


## Your health as an arc on the crosshair's left (filling from the bottom) and your dash
## charges as dots on its right. Each side shows on its own for a moment when it changes
## (a dash shows the dots, a hit or a real heal the arc; the slow regen and dash refills
## don't bring them back); low health keeps the arc.
func _draw_crosshair_ring(c: Vector2) -> void:
	var now := _now()
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	var low := frac <= low_health_at
	var side := ring_alphas()
	var a := side.x * ring_opacity
	var r := ring_r()
	var span := deg_to_rad(ring_arc)   # each side
	var start := health_arc_from()
	if a > 0.0:
		_draw_health_arc(c, r, span, start, frac, low, now, a)
	if player.dash == null:
		return
	var dmax: int = player.dash.max_charges()
	var da := side.y * ring_opacity * (WAITING_DIM if player.dash.waiting() else 1.0)   # (dim: you can't dash again yet)
	if da <= 0.0:
		return
	if not dashes_as_dots:   # (arc pieces round the right, the first charge lowest, filling upward like the health arc)
		var gap := deg_to_rad(dash_gap)
		var piece := (span - gap * float(dmax - 1)) / float(dmax)
		for i in dmax:
			var a0 := span * 0.5 - float(i) * (piece + gap)
			var fill := clampf(player.dash.charges - float(i), 0.0, 1.0)
			_ring_arc(c, r, a0, a0 - piece, ring_empty_color, da, true)
			if fill > 0.0:
				_ring_arc(c, r, a0, a0 - piece * fill, Color(UiStyle.MOVE, UiStyle.MOVE.a * (1.0 if fill >= 1.0 else 0.55)), da, false)
		return
	for i in dmax:
		var ang := (float(dmax - 1) * 0.5 - float(i)) * dash_dot_gap / r   # side by side round the right, centred; the first charge lowest (fills bottom up, like the health arc)
		var p := c + Vector2(cos(ang), sin(ang)) * r
		var fill := clampf(player.dash.charges - float(i), 0.0, 1.0)
		UiStyle.dot(self, p, 4.5, Color(0, 0, 0, 0.5 * da))
		UiStyle.dot(self, p, 3.0, Color(UiStyle.MOVE, (0.95 if fill >= 1.0 else 0.15 + 0.4 * fill) * da))




## The crosshair ring's radius: ring_radius; with Space From Spread above 0, pushed out past the
## weapon's spread circle by that much (its inner edge clear of the spread).
func ring_r() -> float:
	var r := ring_radius
	if ring_space_from_spread > 0.0 and crosshair and crosshair_style() in [1, 2, 4]:
		r = maxf(r, spread_radius() + (7.0 if crosshair_style() == 1 else 0.0) + ring_space_from_spread + ring_thickness * 0.5 + ring_edge)   # (the circle's ticks reach 7 px out)
	return r

## How visible each side of the crosshair ring is now: x = health (left), y = dash (right).
## Each fades on its own after its own change; low health keeps the health side.
func ring_alphas() -> Vector2:
	if player != null and player.health <= 0.0:
		return Vector2.ZERO   # (dead: nothing round the crosshair)
	if always_on() or ring_always:
		return Vector2.ONE
	var a := shown("ring_health", ring_fade_after)
	if player != null and player.max_health > 0.0 and player.health / player.max_health <= low_health_at:
		a = maxf(a, 0.85)
	return Vector2(a, shown("ring_dash", ring_fade_after))


func _draw_health_arc(c: Vector2, r: float, span: float, start: float, frac: float, low: bool, now: float, a: float) -> void:
	_ring_arc(c, r, start, start + span, ring_empty_color, a, true)
	if frac > 0.0:
		var col := UiStyle.health_color(frac)   # (the HUD colours: the same as the health bar)
		if low:
			col.a *= 0.7 + 0.3 * sin(now * TAU * 1.5)
		_ring_arc(c, r, start, start + span * frac, col, a, false)


## Where the health arc starts: its lower end, on the left (it fills upward; screen angles grow downward).
func health_arc_from() -> float:
	return PI - deg_to_rad(ring_arc) * 0.5


## One arc of the ring (edge: with its dark edge under it), its thickness and edge from the settings.
func _ring_arc(c: Vector2, r: float, from: float, to: float, col: Color, a: float, edge: bool) -> void:
	var n := maxi(4, int(absf(to - from) * 18.0))
	if edge and ring_edge > 0.0:
		draw_arc(c, r, from, to, n, Color(crosshair_edge_color, crosshair_edge_color.a * a), ring_thickness + 2.0 * ring_edge)
	draw_arc(c, r, from, to, n, Color(col, col.a * a), ring_thickness)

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
		var a := corner_opacity
		UiStyle.hud_panel(cv, r, a)
		UiStyle.dot(cv, Vector2(r.position.x + 10.0, r.position.y + h * 0.5 - 1.0), 4.5, Color(d.color, a))
		UiStyle.hud_text(cv, Vector2(r.position.x + 20.0, r.position.y + h * 0.5 + 4.0), label, UiStyle.HUD_SMALL, Color(d.color.lightened(0.35), a), font)
		cv.draw_rect(Rect2(r.position.x + 4.0, r.end.y - 3.0, (w - 8.0) * c.left_frac(d), 2.0), Color(d.color, 0.9 * a))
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
	var k := condition_edge * best.screen_tint * (0.8 + 0.2 * sin(_now() * TAU * 1.2)) * minf(c.left_frac(best) * 4.0, 1.0)
	var w := minf(size.x, size.y) * 0.12
	for i in 5:
		var col := Color(best.color, k * 0.55 * (1.0 - i / 5.0))
		var d := w * i / 5.0
		draw_rect(Rect2(0.0, d, size.x, w / 5.0), col)
		draw_rect(Rect2(0.0, size.y - d - w / 5.0, size.x, w / 5.0), col)
		draw_rect(Rect2(d, 0.0, w / 5.0, size.y), col)
		draw_rect(Rect2(size.x - d - w / 5.0, 0.0, w / 5.0, size.y), col)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "HUD"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"   ## the Lab tab that section sits in


## The colours that mean one thing everywhere on screen (HudLook; the menus' own and the text
## sizes stay in its file: those are read once).
func lab_sections() -> Array:
	return [["HUD colors", [UiStyle.LOOK], "HUD & screen", false, ["gold", "ink", "cyan", "dim_text", "small", "mid", "big", "outline_px"]]]

