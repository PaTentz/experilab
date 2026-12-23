class_name ScreenEdges
extends HudWidget
## The colour at the edges of the screen: they darken a little and slowly breathe while your health is low, and take the colour of
## your strongest condition (burning: orange, frozen: ice).

@export_group("Status edge")
@export_range(0.0, 1.0, 0.05) var condition_edge := 1.0    ## how strong the colour at the screen's edges is while you burn, freeze and so on. 0 = none

@export_group("Low health edge")
## The screen edges darken a little while your health is low.
@export var low_health_edge := true
## You're low on health at or under this share of it (0.3 = 30%). It goes for everything that looks at that: the screen's edges darken, the health
## side of the ring round the crosshair stays and pulses, and effects made for low health work. More = all of it starts sooner.
@export_range(0.0, 1.0) var low_health_at := 0.3
## How dark that edge gets (0 = not at all, 1 = very). More = harder to miss, but it hides
## more of the screen.
@export_range(0.0, 1.0) var low_health_strength := 0.3

const LOW_COLOR := Color(0.25, 0.0, 0.03)
const LOW_WIDE := 0.16          ## how far in it reaches, as a share of the screen's shorter side
const CONDITION_WIDE := 0.12


func _process(_delta: float) -> void:
	queue_redraw()


func draw_widget() -> void:
	if low_health_edge:
		_draw_low_health()
	_draw_condition()


func _draw_low_health() -> void:
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	if frac > low_health_at or player.health <= 0.0:
		return
	var worse := 0.4 + 0.6 * (1.0 - frac / maxf(low_health_at, 0.01))
	_draw_edge(LOW_WIDE, 6, LOW_COLOR, low_health_strength * worse * (0.75 + 0.25 * sin(hud.now() * TAU * 0.8)))


func _draw_condition() -> void:
	var c := player.conditions
	if c == null or c.active.is_empty():
		return
	var best: ConditionDef = null
	for d: ConditionDef in c.active:
		if d.screen_tint > 0.0 and (best == null or d.screen_tint > best.screen_tint):
			best = d
	if best == null:
		return
	var pulse := 0.8 + 0.2 * sin(hud.now() * TAU * 1.2)
	_draw_edge(CONDITION_WIDE, 5, best.color, condition_edge * best.screen_tint * pulse * minf(c.left_frac(best) * 4.0, 1.0) * 0.55)


## A soft frame, `strength` solid at the very edge and fading inwards in `steps`.
func _draw_edge(share: float, steps: int, color: Color, strength: float) -> void:
	var step := minf(size.x, size.y) * share / steps
	for i in steps:
		var col := Color(color, strength * (1.0 - i / float(steps)))
		var d := step * i
		draw_rect(Rect2(0.0, d, size.x, step), col)
		draw_rect(Rect2(0.0, size.y - d - step, size.x, step), col)
		draw_rect(Rect2(d, 0.0, step, size.y), col)
		draw_rect(Rect2(size.x - d - step, 0.0, step, size.y), col)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
## (Low Health Threshold isn't one: more than this edge goes by it.)
func lab_needs() -> Dictionary:
	return {"low_health_strength": {"low_health_edge": [true]}}
