class_name Hud
extends Control
## What you see over the game while you play: the crosshair and what's round it, the panel with your health and ammo, the flashes, the
## counters. Each piece is a node of its own in scenes/ui/hud.tscn with a small script in scripts/ui/hud/ (HudWidget); this is what
## they share: whose HUD it is, how solid all of it is, and the clock that lets parts come up when something changes and fade again.
##
## The colours, text sizes and the outline are one file: resources/ui/hud_look.tres (read through UiStyle). What a weapon shows of its
## own it draws itself (WeaponHandler: draw_crosshair, draw_meter, readout), and so does a move (Ability.draw_meter).
## Not in here: the boss bar and the end of a fight (FightUi), the style meter (StyleMeterHud), the 3-2-1 (Countdown).

@export var player: Player

@export_group("Whole HUD")
## How solid everything on the HUD is, all at once (health, ammo, crosshair, rings, arrows, speed lines, the flashes over the screen): 1 = solid, 0 = nothing on screen. Damage numbers and enemies' bars have their own.
@export_range(0.0, 1.0, 0.05) var hud_opacity := 1.0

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

const PERFECT_FADE := 1.2   ## how fast a perfect reload's flash fades, per second

@onready var panel: HudPanel = $Panel
@onready var speed_lines: SpeedLines = $SpeedLines
@onready var flashes: ScreenFlashes = $ScreenFlashes
@onready var scope: ScopeView = $Scope
@onready var crosshair: Crosshair = $Crosshair
@onready var prompt: InteractPrompt = $InteractPrompt
@onready var parry_ring: ParryRing = $ParryRing
@onready var hit_marker: HitMarker = $HitMarker
@onready var health_ring: HealthRing = $HealthRing
@onready var edges: ScreenEdges = $ScreenEdges
@onready var counters: CornerCounters = $CornerCounters
@onready var key_hints: KeyHints = $KeyHints
@onready var gauges: CrosshairGauges = $Gauges
@onready var threat_ring: ThreatRing = $ThreatRing

var perfect_flash := 0.0   ## a perfect reload's flash, 1 fading to 0 (the gun shows it on its reload ring and in the panel)

var lab_section := "HUD"   ## its section in the Lab (F1); its widgets share it
var lab_tab := "HUD & screen"   ## the Lab tab that section sits in

var _clock := 1000.0   # the HUD's own clock: game time, it stops while paused, so pausing doesn't eat a fade
var _changed := {}     # what changed when, by the clock
var _seen := {}        # the last value of each
var _came := {}        # when each part that shows on a change came up


func _ready() -> void:
	add_to_group("hud")
	add_to_group(LabKnobs.GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS   # (a kill moment goes on while paused, so its fade does; the widgets stop: HudWidget)
	if player != null:
		player.did.connect(func(what: StringName) -> void:
			if what == &"perfect_reload":
				perfect_flash = 1.0)


func _process(delta: float) -> void:
	_fade_whole()
	if get_tree().paused:
		return
	_clock += delta
	perfect_flash = maxf(perfect_flash - delta * PERFECT_FADE, 0.0)


## All of it at once: as solid as you set it, and gone while a boss's kill moment plays.
func _fade_whole() -> void:
	modulate.a = hud_opacity * Fx.kill_moment.shown()


## Nothing else owns the screen's middle: no scope, no wheel open.
func centre_free() -> bool:
	return player != null and not player.scoped() and not wheel_open()


func wheel_open() -> bool:
	return Pad.wheel_open or (player.loadout != null and player.loadout.radial_open)


# ---------------------------------------------------------------- parts that show when something changes

func now() -> float:
	return _clock


## `what` changed just now: what shows on it comes up.
func note(what: String) -> void:
	_changed[what] = _clock


## `what` is `value` now: it counts as a change when that's another value than last time.
func note_value(what: String, value: Variant) -> void:
	if _seen.has(what) and _seen[what] != value:
		note(what)
	_seen[what] = value


## The same for a number that only counts when it goes up...
func note_rise(what: String, value: float) -> void:
	if _seen.has(what) and value > float(_seen[what]):
		note(what)
	_seen[what] = value


## ...or down.
func note_fall(what: String, value: float) -> void:
	if _seen.has(what) and value < float(_seen[what]):
		note(what)
	_seen[what] = value


## How visible a show-on-change part is now (1 = just changed or always on, fading to 0).
## `after`, `fade_in`, `fade_out`: its own times in seconds (below 0 = the HUD's).
func shown(what: String, after := -1.0, fade_in := -1.0, fade_out := -1.0) -> float:
	if always_show:
		return 1.0
	var wait := fade_after if after < 0.0 else after
	var come := fade_in_time if fade_in < 0.0 else fade_in
	var go := fade_out_time if fade_out < 0.0 else fade_out
	var since := _clock - float(_changed.get(what, -100.0))
	if since >= wait + go:
		_came.erase(what)
		return 0.0
	if not _came.has(what):   # (a change while it's up doesn't fade it in again)
		_came[what] = _changed[what]
	var up := clampf((_clock - float(_came[what])) / come, 0.0, 1.0) if come > 0.0 else 1.0
	return up * clampf(1.0 - (since - wait) / maxf(go, 0.001), 0.0, 1.0)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The colours that mean one thing everywhere on screen (HudLook; the menus' own and the text
## sizes stay in its file: those are read once).
func lab_sections() -> Array:
	return [["HUD colors", [UiStyle.LOOK], "HUD & screen", false, ["gold", "ink", "cyan", "dim_text", "small", "mid", "big", "outline_px"]]]


## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var fades := {"always_show": [false]}
	return {"fade_after": fades, "fade_in_time": fades, "fade_out_time": fades}
