class_name FightUi
extends Control
## What a fight shows you (scenes/ui/fight_ui.tscn; docs/boss_kit.md): the boss bar (a second one under it when two are one boss), the small
## bars over normal enemies (SmallBars) and the screen a fight ends with (FightEnd). This one keeps count of everyone's health, places the
## boss bars and says what is up; each part is a scene or a node with its own look. What you can't see (the boss, attacks) is the ring
## round the crosshair: ThreatRing.

@export_group("Boss bar")
## Shows the bar of the boss (or mini-boss) you're fighting.
@export var boss_bar := true
## How wide the boss bar is, in pixels (a mini-boss's is 60% of it).
@export var bar_width := 620.0
## The boss bar sits at the top of the screen, in the middle (off: at the bottom).
@export var bar_at_top := false
## How high the boss bar sits above the bottom of the screen, in pixels.
@export var bar_bottom := 112.0
## With Boss Bar At Top: how far the bar sits from the top of the screen, in pixels (its name is just above it). More = lower.
@export_range(30.0, 400.0, 1.0) var bar_top := 44.0
## After a hit, how long (seconds) the part you took stays light before it drains away, on a boss's bar and on the small ones over
## normal enemies. More = easier to see how much one hit did.
@export var chip_delay := 0.5
## How fast that light part drains, in bar-widths per second, on both kinds of bars. More = gone sooner.
@export var chip_speed := 0.8
## How solid the boss bar is: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var bar_opacity := 1.0
## How long a boss's health bar takes to appear, in seconds. 0 = at once.
@export_range(0.0, 3.0, 0.05) var bar_fade_in := 0.4
## Shows its posture under the bar while it builds.
@export var posture_bar := true

@export_group("Death and win screen")
## After you die in a fight arena: how far you got, the try, what killed you, your best.
@export var death_screen := true
## After you win a fight: who you beat, your tries, your time and which key leaves. Off = nothing on screen, the key still works.
@export var win_screen := true
## How dark the screen gets behind the words, on the death screen and the win screen: 1 = as normal, 0 = not at all.
@export_range(0.0, 1.0, 0.05) var end_dark := 1.0
## Where a won fight opens a way on (the Pit's ceiling), its words and the dark behind them go after this many seconds, so you see it.
@export_range(1.0, 20.0, 0.5) var won_stays := 3.5

## One fighter's health as its bar shows it.
class Bar:
	var left := 1.0      ## the health it has, 0..1
	var chip := 1.0      ## the light part: what it had before your last hits, on its way down to `left`
	var hold := 0.0      ## seconds until that part goes on draining
	var since := -1.0    ## when its fight with you began (below 0: not yet)


	func step(now_left: float, delta: float, ui: FightUi) -> void:
		if now_left < left:
			hold = ui.chip_delay
		left = now_left
		if chip < left:
			chip = left
		elif hold > 0.0:
			hold -= delta
		else:
			chip = move_toward(chip, left, ui.chip_speed * delta)


const BAR_STEP := 38.0   ## two bars, one above the other: the second this many pixels lower, room for its name

var lab_section := "Fight UI"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"

var player: Player      ## who's playing, and the arena there is: looked up once a frame (null: none)
var arena: FightArena

@onready var bar: BossBar = $BossBar          ## the boss's
@onready var bar_2: BossBar = $BossBar2       ## the second one's, when two are one boss (Pair): under the first
@onready var end_screen: FightEnd = $FightEnd

var _bars := {}   # fighter id -> Bar


func _ready() -> void:
	add_to_group(&"fight_ui")
	add_to_group(LabKnobs.GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Control in [bar, bar_2, end_screen]:   # (the scene shows them, filled in with an example)
		part.visible = false


func _process(delta: float) -> void:
	player = get_tree().get_first_node_in_group("player") as Player
	arena = get_tree().get_first_node_in_group("fight_arenas") as FightArena
	_count(delta)
	_show_boss()
	end_screen.visible = ended() and (win_screen if arena.won else death_screen) and not (arena.won and Fx.kill_moment.active())
	if end_screen.visible:
		end_screen.fill(self)


## The fight is lost or won: only the end screen shows.
func ended() -> bool:
	return arena != null and (arena.lost or arena.won)


## How `f`'s bar stands (full, for one it hasn't seen yet).
func bar_of(f: Fighter) -> Bar:
	return _bars.get(f.get_instance_id(), Bar.new())


func _count(delta: float) -> void:
	var here := {}
	for f in Fighters.all():
		var id := f.get_instance_id()
		var left := clampf(f.health.health / maxf(f.health.max_health, 1.0), 0.0, 1.0)
		var b: Bar = _bars.get(id)
		if b == null:
			b = Bar.new()
			b.left = left
			b.chip = left
		b.step(left, delta, self)
		if b.since < 0.0 and f.fighting():
			b.since = Fx.now()
		here[id] = b
	_bars = here


# ---------------------------------------------------------------- the boss bar

func _show_boss() -> void:
	var f := Fighters.boss_in_focus(player, arena) if boss_bar and not ended() else null
	var both: Array[Fighter] = []
	if f != null and f.pair != null:
		both = f.pair.both
	elif f != null:
		both.append(f)
	bar.visible = both.size() > 0
	bar_2.visible = both.size() > 1
	if bar.visible:
		_fill(bar, both[0], 0, both.size())
	if bar_2.visible:
		_fill(bar_2, both[1], 1, both.size())


## `nth` of `of` bars, one above the other, the first on top.
func _fill(b: BossBar, f: Fighter, nth: int, of: int) -> void:
	var small := f.def.tier == FighterDef.Tier.MINI_BOSS
	var w := minf(bar_width * (0.6 if small else 1.0), minf(size.x * 0.7, size.x - 2.0 * (HudPanel.RIGHT + 16.0)))   # (clear of the HUD panel and its weapon list)
	b.position = Vector2((size.x - w) * 0.5, bar_top + BAR_STEP * nth if bar_at_top else size.y - bar_bottom - BAR_STEP * (of - 1 - nth))
	b.size = Vector2(w, 7.0 if small else 9.0)
	var state := bar_of(f)
	b.modulate.a = bar_opacity * (clampf((Fx.now() - state.since) / maxf(bar_fade_in, 0.001), 0.0, 1.0) if state.since >= 0.0 else 1.0)
	b.fill(f, state, arena.starts_at() if arena != null else 1, posture_bar)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var boss := {"boss_bar": [true]}
	var any_bar := {LabKnobs.ANY: [{"small_bars": [true]}, boss]}
	return {"bar_width": boss, "bar_at_top": boss, "bar_opacity": boss, "bar_fade_in": boss, "posture_bar": boss,
		"bar_bottom": {"boss_bar": [true], "bar_at_top": [false]}, "bar_top": {"boss_bar": [true], "bar_at_top": [true]}, "chip_delay": any_bar, "chip_speed": any_bar,
		"end_dark": {LabKnobs.ANY: [{"death_screen": [true]}, {"win_screen": [true]}]}, "won_stays": {win_screen = [true]}}
