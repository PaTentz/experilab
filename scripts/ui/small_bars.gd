class_name SmallBars
extends Control
## The small health bars over normal enemies, for a few seconds after you hit them (a boss's is the BossBar). A node of
## scenes/ui/fight_ui.tscn; how full each one is comes from FightUi.

@export_group("Small bars")
## Normal enemies show a small bar over them for a while after you hit them.
@export var small_bars := true
## How long (seconds) a small bar stays after your last hit on it.
@export var small_bar_time := 3.0
## How solid those small bars are: 1 = solid, 0.5 = see-through, 0 = gone.
@export_range(0.0, 1.0, 0.05) var small_bar_opacity := 1.0
## How long a small bar takes to appear after your first hit, in seconds. 0 = at once.
@export_range(0.0, 2.0, 0.05) var small_bar_fade_in := 0.0
## How long it takes to go away, in seconds (the end of small_bar_time). 0 = gone at once.
@export_range(0.0, 3.0, 0.05) var small_bar_fade_out := 0.6
## The colour of the health left in a small bar.
@export var small_bar_color := Color(0.78, 0.16, 0.2)
## The colour of the part your last hit took, before it drains away.
@export var small_bar_lost_color := Color(1.0, 0.92, 0.85, 0.7)
## How wide a small bar is, in pixels (a strong enemy's is 40% wider). The build-up rings beside it keep this far out, with
## the bars off too.
@export_range(10.0, 200.0, 1.0) var small_bar_width := 46.0:
	set(v):
		small_bar_width = v
		half_width = _half()
## How thick a small bar is, in pixels.
@export_range(1.0, 20.0, 0.5) var small_bar_height := 4.0

const STRONG_WIDER := 1.4   ## a strong enemy's is this much wider

## Half of the widest one, in pixels: what else stands over an enemy keeps beside it (ConditionLook).
static var half_width := 32.0

var lab_section := "Fight UI"   ## in the Lab, with the rest of the fight's
var lab_tab := "HUD & screen"

var _came := {}   # fighter id -> when its bar came up (more hits don't fade it in again)

@onready var _ui := get_parent() as FightUi


func _ready() -> void:
	add_to_group(LabKnobs.GROUP)
	add_to_group(&"pop_ups")   # (drawn again when the Lab changes a setting, paused too)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	half_width = _half()


func _half() -> float:
	return small_bar_width * STRONG_WIDER * 0.5


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not small_bars or not is_instance_valid(_ui.player) or _ui.ended():
		return
	for f in Fighters.all():
		if f.def.tier >= FighterDef.Tier.MINI_BOSS:
			continue
		var id := f.get_instance_id()
		var age := Fx.now() - f.hurt_at
		if age > small_bar_time or f.health.is_dead:
			_came.erase(id)
			continue
		if not _came.has(id):
			_came[id] = f.hurt_at
		var a := small_bar_opacity * clampf((small_bar_time - age) / maxf(small_bar_fade_out, 0.001), 0.0, 1.0)
		if small_bar_fade_in > 0.0:
			a *= clampf((Fx.now() - float(_came[id])) / small_bar_fade_in, 0.0, 1.0)
		_draw_bar(f, a)


func _draw_bar(f: Fighter, a: float) -> void:
	var over := f.over_head()
	var cam := _ui.player.screen_camera()
	if cam.is_position_behind(over):
		return
	var at := cam.unproject_position(over)
	var w := small_bar_width * (STRONG_WIDER if f.def.tier == FighterDef.Tier.STRONG else 1.0)
	var left := Vector2(at.x - w * 0.5, at.y)
	var b := _ui.bar_of(f)
	draw_rect(Rect2(left, Vector2(w, small_bar_height)).grow(1.5), Color(0, 0, 0, 0.6 * a))
	draw_rect(Rect2(left, Vector2(w * b.chip, small_bar_height)), Color(small_bar_lost_color, small_bar_lost_color.a * a))
	draw_rect(Rect2(left, Vector2(w * b.left, small_bar_height)), Color(small_bar_color, small_bar_color.a * a))


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {"small_bars": [true]}, PackedStringArray(["small_bar_width"]))
